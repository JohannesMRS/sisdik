import unittest

import cv2
import numpy as np

import app


class FaceMatchTest(unittest.TestCase):
    def test_strict_threshold_rejects_dissimilar_input(self):
        rng = np.random.default_rng(42)
        base = rng.integers(30, 220, size=(200, 200), dtype=np.uint8)
        samples = [
            np.clip(base.astype(np.int16) + offset, 0, 255).astype(np.uint8)
            for offset in (-12, -6, 0, 6, 12)
        ]

        genuine_match, genuine_distance = app.match_enrolled_face(samples, samples[2])
        other_pattern = cv2.flip(base, 1)
        impostor_match, impostor_distance = app.match_enrolled_face(samples, other_pattern)

        self.assertTrue(genuine_match)
        self.assertEqual(genuine_distance, 0.0)
        self.assertFalse(impostor_match)
        self.assertGreater(impostor_distance, app.FACE_MATCH_THRESHOLD)


if __name__ == '__main__':
    unittest.main()