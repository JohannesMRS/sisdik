# SISDIK Face Service Lokal

Layanan Face Recognition lokal berbasis OpenCV **YuNet** (deteksi wajah + 5 landmark) dan **SFace** (vektor ciri 128 dimensi) untuk MVP tugas.

- Enrolmen menerima tepat lima sampel pose ringan (lurus, kiri, kanan, atas, bawah). Tiap wajah diluruskan berdasarkan landmark lalu diubah menjadi vektor ciri. Sampel 2–5 harus konsisten dengan sampel 1 (orang yang sama).
- Login mencocokkan satu selfie dengan kelima vektor; cocok jika cosine similarity tertinggi ≥ 0,50. Ambang resmi opencv_zoo 0,363 dinaikkan setelah uji HP: pemilik 0,876–0,959, wajah lain 0,318.
- Yang disimpan Express hanya vektor ciri (NPZ key `features`), bukan foto. Template LBPH lama ditolak (409) dan pengguna harus mendaftar ulang.
- Liveness (tantangan toleh): `/verify` menerima `file` (lurus), `turn_file` (menoleh), dan `direction` (`left`/`right`, dari challenge Express). Kedua foto harus cocok dengan template dan rasio yaw (hidung relatif titik tengah mata) harus berubah ≥ 0,12 ke arah tantangan. Tanda arah "kiri" dikalibrasi dari sampel enrolmen 2 (kiri) dan 3 (kanan) sehingga tahan kamera yang mencerminkan foto; template tanpa data yaw memakai default `FACE_LEFT_YAW_SIGN` (env, `1` atau `-1`).
- Terminal mencatat `verified`, `similarity`, `liveness`, arah, dan nilai yaw saja (tanpa foto, NIM, atau template).

## Persiapan model

```bash
cd face-service
# Model YuNet + SFace (±39 MB) sudah di-commit di models/, jadi biasanya tidak perlu diunduh.
# Jalankan ini hanya bila file di models/ hilang atau rusak:
./download_models.sh
```

## Jalankan

```bash
cd face-service
.venv/bin/uvicorn app:app --host 0.0.0.0 --port 8001
```

Health check: `curl http://localhost:8001/health` → model `opencv-yunet-sface-v3`.

Uji: `.venv/bin/python -m unittest -v`

## Batas MVP

- Tidak setara Face Unlock Class 2/3.
- Liveness hanya tantangan toleh sederhana: foto cetak/diam ditolak, tetapi rekaman video pemilik yang menoleh masih dapat lolos.
- Foto selfie yang dikirim tidak disimpan oleh FastAPI.
- Gunakan password sebagai fallback.
