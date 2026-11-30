# SISDIK Face Service Lokal

Layanan Face Recognition lokal berbasis OpenCV LBPH untuk MVP tugas.

## Jalankan

```bash
cd /mnt/data/Polmed/mobiledev/sisdik/face-service
.venv/bin/uvicorn app:app --host 0.0.0.0 --port 8001
```

Health check:

```bash
curl http://localhost:8001/health
```

## Batas MVP

- Tidak setara Face Unlock Class 2/3.
- Liveness kuat tidak tersedia.
- Foto selfie yang dikirim tidak disimpan oleh FastAPI.
- Embedding disimpan PostgreSQL melalui Express, bukan foto mentah.
- Gunakan password sebagai fallback.
