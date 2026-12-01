# SISDIK Face Service Lokal

Layanan Face Recognition lokal berbasis OpenCV LBPH untuk MVP tugas.

Enrolmen menerima tepat lima sampel wajah berpose ringan berbeda (lurus, kiri, kanan, atas, bawah) untuk melatih satu recognizer. Saat login, satu gambar dibandingkan dengan tiap sampel itu. Lima gambar hanya diproses sementara; yang dikembalikan dan disimpan Express adalah template array wajah, bukan file foto. Threshold LBPH 30 dipilih secara konservatif setelah nilai 90 terbukti menerima input berbeda pada uji sintetis; genuine-user rate masih perlu diuji pada perangkat. Ini bukan kontrol autentikasi produksi dan tidak memiliki liveness detection.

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
