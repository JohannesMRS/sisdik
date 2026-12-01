from io import BytesIO
import logging
import os
from pathlib import Path

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile

app = FastAPI(title="SISDIK Local Face Service")

# Logger sendiri agar baris diagnostik INFO tampil di terminal uvicorn.
logger = logging.getLogger("sisdik.face")
logger.setLevel(logging.INFO)
if not logger.handlers:
    _handler = logging.StreamHandler()
    _handler.setFormatter(logging.Formatter("%(levelname)s:     %(name)s - %(message)s"))
    logger.addHandler(_handler)
    logger.propagate = False

MODEL_VERSION = "opencv-yunet-sface-v3"
MODEL_DIR = Path(__file__).resolve().parent / "models"
DETECTOR_MODEL = MODEL_DIR / "face_detection_yunet_2023mar.onnx"
RECOGNIZER_MODEL = MODEL_DIR / "face_recognition_sface_2021dec.onnx"

# Ambang cosine similarity; nilai >= ambang dianggap orang yang sama. Rekomendasi resmi SFace 0,363
# dinaikkan ke 0,50 setelah uji HP 2026-12-01: pemilik 0,876-0,959, wajah lain 0,318 (margin 0,363 terlalu tipis).
FACE_MATCH_THRESHOLD = 0.50
# Skor minimal YuNet agar kotak dianggap wajah.
DETECTION_SCORE_THRESHOLD = 0.8
# Gambar besar diperkecil agar deteksi tetap cepat di CPU.
MAX_IMAGE_SIDE = 640
ENROLL_SAMPLE_COUNT = 5
# Indeks sampel enrolmen "toleh kiri" dan "toleh kanan" (urutan prompt Flutter).
ENROLL_LEFT_INDEX = 1
ENROLL_RIGHT_INDEX = 2
# Selisih rasio yaw minimal (hidung relatif terhadap titik tengah mata) agar dianggap menoleh.
MIN_YAW_DELTA = 0.12
# Tanda yaw saat pengguna menoleh ke kirinya pada foto yang tidak dicerminkan.
# Dipakai hanya bila template tidak punya data yaw enrolmen untuk kalibrasi.
DEFAULT_LEFT_YAW_SIGN = 1.0 if os.getenv("FACE_LEFT_YAW_SIGN", "1") != "-1" else -1.0

_detector = None
_recognizer = None


def get_models():
    """Muat model YuNet dan SFace sekali saja (lazy)."""
    global _detector, _recognizer
    if _detector is None or _recognizer is None:
        missing = [path.name for path in (DETECTOR_MODEL, RECOGNIZER_MODEL) if not path.is_file()]
        if missing:
            logger.error("File model tidak ditemukan: %s. Jalankan download_models.sh.", ", ".join(missing))
            raise HTTPException(status_code=503, detail="Model pengenalan wajah belum tersedia")
        _detector = cv2.FaceDetectorYN.create(
            str(DETECTOR_MODEL), "", (320, 320), DETECTION_SCORE_THRESHOLD, 0.3, 5000
        )
        _recognizer = cv2.FaceRecognizerSF.create(str(RECOGNIZER_MODEL), "")
    return _detector, _recognizer


def decode_image(data: bytes):
    # IMREAD_COLOR juga menerapkan orientasi EXIF dari kamera HP.
    image = cv2.imdecode(np.frombuffer(data, dtype=np.uint8), cv2.IMREAD_COLOR)
    if image is None:
        raise HTTPException(status_code=400, detail="Gambar tidak valid")
    height, width = image.shape[:2]
    scale = MAX_IMAGE_SIDE / max(height, width)
    if scale < 1:
        image = cv2.resize(image, (round(width * scale), round(height * scale)), interpolation=cv2.INTER_AREA)
    return image


def detect_face(image):
    """Kembalikan baris deteksi YuNet (kotak + 5 landmark) untuk wajah terbesar."""
    detector, _ = get_models()
    height, width = image.shape[:2]
    detector.setInputSize((width, height))
    _, faces = detector.detect(image)
    if faces is None or len(faces) == 0:
        raise HTTPException(
            status_code=400,
            detail="Wajah tidak terdeteksi. Hadapkan wajah lebih dekat ke kamera, tambah pencahayaan, lalu ulangi.",
        )
    return max(faces, key=lambda face: face[2] * face[3])


def yaw_ratio(face):
    """Perkiraan arah toleh: posisi hidung relatif terhadap titik tengah mata, dibagi jarak mata.

    Landmark YuNet: [4:6] mata kanan, [6:8] mata kiri, [8:10] ujung hidung. Nilai ~0 saat lurus.
    """
    right_eye = np.array(face[4:6], dtype=np.float32)
    left_eye = np.array(face[6:8], dtype=np.float32)
    eye_distance = float(np.linalg.norm(left_eye - right_eye))
    if eye_distance < 1e-3:
        return 0.0
    eye_mid_x = (right_eye[0] + left_eye[0]) / 2
    return float((face[8] - eye_mid_x) / eye_distance)


def analyze_face(image):
    """Luruskan wajah berdasarkan landmark lalu hasilkan vektor ciri SFace ternormalisasi dan rasio yaw."""
    _, recognizer = get_models()
    face = detect_face(image)
    aligned = recognizer.alignCrop(image, face)
    feature = recognizer.feature(aligned).flatten().astype(np.float32)
    return feature / np.linalg.norm(feature), yaw_ratio(face)


def extract_feature(image):
    return analyze_face(image)[0]


def left_yaw_sign(enroll_yaws):
    """Tentukan tanda yaw "kiri" dari sampel enrolmen kiri/kanan agar tahan terhadap kamera yang mencerminkan foto."""
    if enroll_yaws is not None and len(enroll_yaws) > ENROLL_RIGHT_INDEX:
        difference = float(enroll_yaws[ENROLL_LEFT_INDEX] - enroll_yaws[ENROLL_RIGHT_INDEX])
        if abs(difference) >= MIN_YAW_DELTA:
            return 1.0 if difference > 0 else -1.0
    return DEFAULT_LEFT_YAW_SIGN


def check_turn(front_yaw, turn_yaw, direction, left_sign):
    """Liveness: foto kedua harus menoleh ke arah tantangan dibandingkan foto lurus."""
    expected_sign = left_sign if direction == "left" else -left_sign
    delta = (turn_yaw - front_yaw) * expected_sign
    return delta >= MIN_YAW_DELTA, float(delta)


def match_enrolled_face(stored_features, query_feature):
    """Ambil cosine similarity tertinggi terhadap tiap pose terdaftar."""
    stored = np.asarray(stored_features, dtype=np.float32)
    stored = stored / np.linalg.norm(stored, axis=1, keepdims=True)
    query = np.asarray(query_feature, dtype=np.float32)
    query = query / np.linalg.norm(query)
    similarity = float(np.max(stored @ query))
    return similarity >= FACE_MATCH_THRESHOLD, similarity


def load_template(embedding: str):
    try:
        archive = np.load(BytesIO(bytes.fromhex(embedding)))
    except Exception:
        raise HTTPException(status_code=400, detail="Embedding tidak valid")
    if "features" not in archive:
        # Template LBPH lama (key faces/face) tidak kompatibel dengan SFace.
        raise HTTPException(
            status_code=409,
            detail="Data wajah versi lama. Login dengan password lalu daftarkan ulang wajah di Profil.",
        )
    yaws = archive["yaws"] if "yaws" in archive else None
    return archive["features"], yaws


@app.get("/health")
def health():
    get_models()
    return {"status": "ok", "mode": "local", "model": MODEL_VERSION}


@app.post("/enroll")
async def enroll(selfies: list[UploadFile] = File(...)):
    if len(selfies) != ENROLL_SAMPLE_COUNT:
        raise HTTPException(status_code=400, detail="Kirim tepat 5 sampel wajah dari berbagai arah")

    features = []
    yaws = []
    for index, selfie in enumerate(selfies, start=1):
        try:
            feature, yaw = analyze_face(decode_image(await selfie.read()))
            features.append(feature)
            yaws.append(yaw)
        except HTTPException as error:
            if error.status_code == 400:
                raise HTTPException(status_code=400, detail=f"Sampel {index} ditolak: {error.detail}") from error
            raise

    # Pastikan kelima sampel berasal dari orang yang sama dengan sampel lurus (sampel 1).
    for index, feature in enumerate(features[1:], start=2):
        same_person, similarity = match_enrolled_face([features[0]], feature)
        logger.info("Konsistensi enrolmen sampel %d: similarity=%.3f", index, similarity)
        if not same_person:
            raise HTTPException(
                status_code=400,
                detail=f"Sampel {index} ditolak: wajah tidak konsisten dengan sampel pertama. Ulangi pendaftaran.",
            )

    logger.info("Yaw enrolmen: %s", " ".join(f"{yaw:.3f}" for yaw in yaws))
    buffer = BytesIO()
    # Yaw disimpan untuk kalibrasi arah kiri/kanan liveness pada kamera perangkat ini.
    np.savez(buffer, features=np.stack(features), yaws=np.asarray(yaws, dtype=np.float32))
    return {"embedding": buffer.getvalue().hex(), "modelVersion": MODEL_VERSION, "sampleCount": len(features)}


@app.post("/verify")
async def verify(
    file: UploadFile = File(...),
    turn_file: UploadFile = File(...),
    direction: str = Form(...),
    embedding: str = Form(...),
):
    if direction not in ("left", "right"):
        raise HTTPException(status_code=400, detail="Arah tantangan tidak valid")
    if not embedding:
        raise HTTPException(status_code=400, detail="Embedding diperlukan")
    stored_features, enroll_yaws = load_template(embedding)

    front_feature, front_yaw = analyze_face(decode_image(await file.read()))
    try:
        turn_feature, turn_yaw = analyze_face(decode_image(await turn_file.read()))
    except HTTPException as error:
        if error.status_code == 400:
            raise HTTPException(status_code=400, detail=f"Foto menoleh: {error.detail}") from error
        raise

    # Kedua foto harus cocok dengan template agar tidak bisa dicampur wajah lain.
    front_match, similarity = match_enrolled_face(stored_features, front_feature)
    turn_match, turn_similarity = match_enrolled_face(stored_features, turn_feature)
    verified = front_match and turn_match
    liveness, yaw_delta = check_turn(front_yaw, turn_yaw, direction, left_yaw_sign(enroll_yaws))

    # Catat metrik lokal saja untuk kalibrasi MVP; jangan log foto, template, atau identifier.
    logger.info(
        "Hasil pencocokan wajah: verified=%s similarity=%.3f turn_similarity=%.3f threshold=%.3f "
        "liveness=%s direction=%s yaw_front=%.3f yaw_turn=%.3f yaw_delta=%.3f min_delta=%.2f",
        verified, similarity, turn_similarity, FACE_MATCH_THRESHOLD,
        liveness, direction, front_yaw, turn_yaw, yaw_delta, MIN_YAW_DELTA,
    )
    return {
        "verified": verified,
        "liveness": liveness,
        "similarity": similarity,
        "turnSimilarity": turn_similarity,
        "yawDelta": yaw_delta,
        "threshold": FACE_MATCH_THRESHOLD,
    }
