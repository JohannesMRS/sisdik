import asyncio
from io import BytesIO
import unittest

import cv2
import numpy as np
from fastapi import HTTPException

import app


def unit(vector):
    vector = np.asarray(vector, dtype=np.float32)
    return vector / np.linalg.norm(vector)


class FaceMatchTest(unittest.TestCase):
    def setUp(self):
        rng = np.random.default_rng(42)
        self.owner = unit(rng.normal(size=128))
        self.other = unit(rng.normal(size=128))

    def test_menerima_vektor_mirip_dengan_salah_satu_pose(self):
        # Lima pose: satu sangat mirip dengan query, sisanya acak.
        rng = np.random.default_rng(7)
        stored = [unit(rng.normal(size=128)) for _ in range(4)] + [self.owner]
        query = unit(self.owner + 0.3 * unit(rng.normal(size=128)))
        verified, similarity = app.match_enrolled_face(stored, query)
        self.assertTrue(verified)
        self.assertGreaterEqual(similarity, app.FACE_MATCH_THRESHOLD)

    def test_menolak_vektor_orang_lain(self):
        verified, similarity = app.match_enrolled_face([self.owner] * 5, self.other)
        self.assertFalse(verified)
        self.assertLess(similarity, app.FACE_MATCH_THRESHOLD)

    def test_template_lbph_lama_ditolak_dengan_409(self):
        buffer = BytesIO()
        np.savez(buffer, faces=np.zeros((5, 200, 200), dtype=np.uint8))
        with self.assertRaises(HTTPException) as context:
            app.load_template(buffer.getvalue().hex())
        self.assertEqual(context.exception.status_code, 409)

    def test_load_template_mengembalikan_yaw_bila_ada(self):
        buffer = BytesIO()
        np.savez(buffer, features=np.stack([self.owner] * 5), yaws=np.array([0, 0.3, -0.3, 0, 0], dtype=np.float32))
        features, yaws = app.load_template(buffer.getvalue().hex())
        self.assertEqual(features.shape, (5, 128))
        self.assertAlmostEqual(float(yaws[1]), 0.3, places=5)

    def test_embedding_rusak_ditolak_dengan_400(self):
        with self.assertRaises(HTTPException) as context:
            app.load_template("bukan-hex")
        self.assertEqual(context.exception.status_code, 400)


def face_row(nose_x):
    """Baris YuNet buatan: mata di x=40 dan x=60 (jarak 20), hidung di nose_x."""
    row = np.zeros(15, dtype=np.float32)
    row[4:10] = [40, 50, 60, 50, nose_x, 60]
    return row


class LivenessTest(unittest.TestCase):
    def test_yaw_ratio_nol_saat_lurus_dan_bertanda_saat_menoleh(self):
        self.assertAlmostEqual(app.yaw_ratio(face_row(50)), 0.0)
        self.assertAlmostEqual(app.yaw_ratio(face_row(56)), 0.3, places=5)
        self.assertAlmostEqual(app.yaw_ratio(face_row(44)), -0.3, places=5)

    def test_kalibrasi_arah_dari_sampel_enrolmen(self):
        self.assertEqual(app.left_yaw_sign(np.array([0, 0.3, -0.3, 0, 0])), 1.0)
        # Kamera yang mencerminkan foto membalik tanda.
        self.assertEqual(app.left_yaw_sign(np.array([0, -0.3, 0.3, 0, 0])), -1.0)
        # Tanpa data atau selisih terlalu kecil: pakai default.
        self.assertEqual(app.left_yaw_sign(None), app.DEFAULT_LEFT_YAW_SIGN)
        self.assertEqual(app.left_yaw_sign(np.array([0, 0.02, 0.0, 0, 0])), app.DEFAULT_LEFT_YAW_SIGN)

    def test_menoleh_sesuai_arah_lolos(self):
        self.assertTrue(app.check_turn(0.0, 0.25, "left", 1.0)[0])
        self.assertTrue(app.check_turn(0.0, -0.25, "right", 1.0)[0])
        self.assertTrue(app.check_turn(0.0, -0.25, "left", -1.0)[0])

    def test_arah_salah_atau_tidak_menoleh_ditolak(self):
        self.assertFalse(app.check_turn(0.0, -0.25, "left", 1.0)[0])
        self.assertFalse(app.check_turn(0.0, 0.05, "left", 1.0)[0])
        # Dua foto diam yang identik (foto cetak) tidak punya perubahan yaw.
        self.assertFalse(app.check_turn(0.1, 0.1, "right", 1.0)[0])


class FaceModelTest(unittest.TestCase):
    """Butuh file model ONNX; jalankan download_models.sh terlebih dahulu."""

    def test_model_termuat_dan_health_ok(self):
        self.assertEqual(app.health()["model"], app.MODEL_VERSION)

    def test_gambar_tanpa_wajah_ditolak(self):
        blank = np.full((480, 640, 3), 200, dtype=np.uint8)
        _, encoded = cv2.imencode(".jpg", blank)
        with self.assertRaises(HTTPException) as context:
            app.extract_feature(app.decode_image(encoded.tobytes()))
        self.assertEqual(context.exception.status_code, 400)

    def test_verify_menolak_template_lama_sebelum_memproses_foto(self):
        buffer = BytesIO()
        np.savez(buffer, face=np.zeros((200, 200), dtype=np.uint8))
        with self.assertRaises(HTTPException) as context:
            asyncio.run(app.verify(file=None, turn_file=None, direction="left", embedding=buffer.getvalue().hex()))
        self.assertEqual(context.exception.status_code, 409)

    def test_verify_menolak_arah_tidak_valid(self):
        with self.assertRaises(HTTPException) as context:
            asyncio.run(app.verify(file=None, turn_file=None, direction="up", embedding="00"))
        self.assertEqual(context.exception.status_code, 400)


if __name__ == "__main__":
    unittest.main()
