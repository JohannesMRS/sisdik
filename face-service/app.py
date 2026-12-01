from io import BytesIO
import logging
import os

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile

app = FastAPI(title="SISDIK Local Face Service")
logger = logging.getLogger("sisdik.face")
FACE_MATCH_THRESHOLD = 30.0
MODEL_VERSION = "opencv-lbph-v2-strict-multipose"
classifier = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_default.xml")
frontal_alt_classifier = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_alt2.xml")
profile_classifier = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_profileface.xml")
recognizer = cv2.face.LBPHFaceRecognizer_create()


def decode_image(data: bytes):
    image = cv2.imdecode(np.frombuffer(data, dtype=np.uint8), cv2.IMREAD_GRAYSCALE)
    if image is None:
        raise HTTPException(status_code=400, detail="Gambar tidak valid")
    return image


def detect_face(image):
    normalized = cv2.equalizeHist(image)
    minimum_size = max(36, min(image.shape[:2]) // 12)
    candidates = []

    # Coba beberapa cascade dan tingkat sensitivitas untuk variasi cahaya serta pose ringan.
    for detector in (classifier, frontal_alt_classifier):
        for source in (image, normalized):
            for neighbors in (5, 3):
                found = detector.detectMultiScale(
                    source,
                    scaleFactor=1.05,
                    minNeighbors=neighbors,
                    minSize=(minimum_size, minimum_size),
                )
                candidates.extend((source, box) for box in found)

    # Cascade profil mengenali wajah yang sedikit menoleh ke kiri atau kanan.
    if not candidates:
        for source in (normalized, cv2.flip(normalized, 1)):
            found = profile_classifier.detectMultiScale(
                source,
                scaleFactor=1.05,
                minNeighbors=3,
                minSize=(minimum_size, minimum_size),
            )
            candidates.extend((source, box) for box in found)

    if not candidates:
        raise HTTPException(
            status_code=400,
            detail="Wajah tidak terdeteksi. Hadapkan wajah lebih dekat ke kamera, tambah pencahayaan, lalu ulangi pendaftaran.",
        )

    source, (x, y, w, h) = max(candidates, key=lambda item: item[1][2] * item[1][3])
    return source[y:y + h, x:x + w]


def normalize_face(face):
    resized = cv2.resize(face, (200, 200))
    return cv2.equalizeHist(resized)


def match_enrolled_face(stored_faces, query_face):
    """Bandingkan dengan tiap pose tersimpan tanpa merata-ratakan identitasnya."""
    normalized_samples = [normalize_face(sample) for sample in stored_faces]
    normalized_query = normalize_face(query_face)
    labels = np.arange(len(normalized_samples), dtype=np.int32)

    verifier = cv2.face.LBPHFaceRecognizer_create()
    verifier.train(normalized_samples, labels)
    label, distance = verifier.predict(normalized_query)
    matched = 0 <= label < len(normalized_samples) and distance <= FACE_MATCH_THRESHOLD
    return matched, float(distance)


@app.get("/health")
def health():
    return {"status": "ok", "mode": "local", "model": MODEL_VERSION}


@app.post("/enroll")
async def enroll(selfies: list[UploadFile] = File(...)):
    if len(selfies) != 5:
        raise HTTPException(status_code=400, detail="Kirim tepat 5 sampel wajah dari berbagai arah")

    faces = []
    for index, selfie in enumerate(selfies, start=1):
        try:
            face = normalize_face(detect_face(decode_image(await selfie.read())))
        except HTTPException as error:
            if error.status_code == 400:
                raise HTTPException(
                    status_code=400,
                    detail=f"Sampel {index} ditolak: {error.detail}",
                ) from error
            raise
        faces.append(face)

    temporary = cv2.face.LBPHFaceRecognizer_create()
    temporary.train(faces, np.arange(len(faces), dtype=np.int32))
    buffer = BytesIO()
    np.savez(buffer, faces=np.stack(faces))
    return {"embedding": buffer.getvalue().hex(), "modelVersion": MODEL_VERSION, "sampleCount": len(faces)}


@app.post("/verify")
async def verify(file: UploadFile = File(...), embedding: str = Form(...)):
    if not embedding:
        raise HTTPException(status_code=400, detail="Embedding diperlukan")
    try:
        archive = np.load(BytesIO(bytes.fromhex(embedding)))
        stored_faces = archive["faces"] if "faces" in archive else archive["face"][None, ...]
    except Exception:
        raise HTTPException(status_code=400, detail="Embedding tidak valid")

    image = decode_image(await file.read())
    face = detect_face(image)
    verified, distance = match_enrolled_face(list(stored_faces), face)
    # Catat metrik lokal saja untuk kalibrasi MVP; jangan log foto, template, atau identifier.
    logger.info(
        "Hasil pencocokan wajah: verified=%s distance=%.2f threshold=%.2f",
        verified,
        distance,
        FACE_MATCH_THRESHOLD,
    )
    return {"verified": verified, "distance": distance, "threshold": FACE_MATCH_THRESHOLD}
