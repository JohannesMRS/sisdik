from io import BytesIO
import os

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile

app = FastAPI(title="SISDIK Local Face Service")
FACE_MATCH_THRESHOLD = 70.0
MODEL_VERSION = "opencv-lbph-v1"
classifier = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_default.xml")
recognizer = cv2.face.LBPHFaceRecognizer_create()


def decode_image(data: bytes):
    image = cv2.imdecode(np.frombuffer(data, dtype=np.uint8), cv2.IMREAD_GRAYSCALE)
    if image is None:
        raise HTTPException(status_code=400, detail="Gambar tidak valid")
    return image


def detect_face(image):
    faces = classifier.detectMultiScale(image, scaleFactor=1.1, minNeighbors=5, minSize=(60, 60))
    if len(faces) == 0:
        raise HTTPException(status_code=400, detail="Wajah tidak terdeteksi")
    x, y, w, h = max(faces, key=lambda box: box[2] * box[3])
    return image[y:y+h, x:x+w]


@app.get("/health")
def health():
    return {"status": "ok", "mode": "local", "model": MODEL_VERSION}


@app.post("/enroll")
async def enroll(file: UploadFile = File(...)):
    data = await file.read()
    image = decode_image(data)
    face = cv2.resize(detect_face(image), (200, 200))
    temporary = cv2.face.LBPHFaceRecognizer_create()
    temporary.train([face], np.array([1], dtype=np.int32))
    buffer = BytesIO()
    np.savez(buffer, face=face)
    return {"embedding": buffer.getvalue().hex(), "modelVersion": MODEL_VERSION}


@app.post("/verify")
async def verify(file: UploadFile = File(...), embedding: str = Form(...)):
    if not embedding:
        raise HTTPException(status_code=400, detail="Embedding diperlukan")
    try:
        stored = np.load(BytesIO(bytes.fromhex(embedding)))["face"]
    except Exception:
        raise HTTPException(status_code=400, detail="Embedding tidak valid")

    image = decode_image(await file.read())
    face = cv2.resize(detect_face(image), (200, 200))

    verifier = cv2.face.LBPHFaceRecognizer_create()
    verifier.train([stored], np.array([1], dtype=np.int32))
    _, distance = verifier.predict(face)
    if distance > FACE_MATCH_THRESHOLD:
        return {"verified": False, "distance": float(distance), "threshold": FACE_MATCH_THRESHOLD}
    return {"verified": True, "distance": float(distance), "threshold": FACE_MATCH_THRESHOLD}
