# Handoff Agen — SISDIK Biometric Face

> **Update 2026-12-01 — terselesaikan:** LBPH diganti OpenCV YuNet + SFace (ambang 0,50) ditambah liveness tantangan toleh kiri/kanan. Uji HP: pemilik berhasil login, wajah teman dan foto di layar ditolak. Isi di bawah adalah catatan historis masa LBPH; status terkini ada di `docs/progres.md` dan `docs/security-design.md`.

Dokumen ini merangkum konteks penting untuk agen yang melanjutkan pekerjaan setelah percakapan ini. Baca bersama instruksi repo di `.github/copilot-instructions.md`, lalu cek `docs/progres.md` dan fase aktif sebelum mengubah source.

## Konteks Proyek dan Aturan

- Monorepo MVP/demo: Flutter (`mobile_app/`), Express CommonJS + PostgreSQL (`backend-api/`), FastAPI/OpenCV (`face-service/`).
- Phase aktif: Phase 5 — Biometric Security. Jangan lompat fase.
- Migrasi/seed/database yang mengubah data jangan dijalankan tanpa instruksi pengguna.
- UI mengikuti `docs/ui-screens.md`; komentar kode Bahasa Indonesia; jangan mengubah area tak terkait.
- Kredensial/biometrik: jangan log token, password, foto selfie, atau template. Diagnostic FastAPI hanya mencatat bool hasil, distance, dan threshold. Catatan privasi: backend `verifyFace` saat user/credential tidak ditemukan saat ini menulis identifier ke metadata audit; tinjau dan minimalkan metadata tersebut pada pekerjaan keamanan terpisah.

## Implementasi yang Relevan

- Enroll lokal: lima foto dari pose lurus/kiri/kanan/atas/bawah; Flutter kirim field `selfies` ke Express `POST /api/v1/auth/face/enroll`; Express meneruskan ke FastAPI `POST /enroll`; FastAPI mendeteksi/crop/normalisasi wajah dan mengembalikan arsip NPZ multi-sampel; Express menyimpan template ke `face_credentials.embedding`.
- Login lokal: Flutter route `/face?mode=login&identifier=...`, ambil satu selfie, panggil `POST /api/v1/auth/face/verify`; Express mengambil credential aktif berdasarkan identifier, lalu mengirim selfie dan template ke FastAPI `POST /verify`. FastAPI mengembalikan HTTP 200 dengan JSON `verified`, `distance`, `threshold`. Backend hanya membuat session/JWT saat `verified == true`; selain itu menjadi HTTP 401 `FACE_INVALID`.
- Model aktif: `opencv-lbph-v2-strict-multipose`, threshold `30.0`, tiap sampel berlabel terpisah. Threshold 90 sebelumnya terlalu permissive dan dilaporkan menerima wajah lain. Jangan naikan threshold tanpa menguji false reject dan false accept pada data perangkat.
- UX fixes: preview kamera dipusatkan; handler sukses Face memakai `context.go('/home')`; `ApiClient` tidak menganggap 401 endpoint login publik sebagai sesi terlindungi yang kedaluwarsa.
- Kalau database masih berisi credential/model lama, model v1 single-face tetap dibaca oleh fallback `archive["face"]`; versi multi-sample memakai key `faces`. Untuk uji terkontrol, pertimbangkan enrollment ulang (dengan persetujuan pengguna dan data demo yang sesuai), jangan menjalankan SQL pengubahan data langsung.

## Gejala Terkini

Pengguna menyatakan flow enrollment → keluar → isi NIM → login Face masih menampilkan “Wajah tidak dikenali”. Server-side log terdahulu punya beberapa `POST /verify` HTTP 200, tetapi HTTP 200 bukan tanda match. Setelahnya FastAPI ditambah diagnostic log:

`Hasil pencocokan wajah: verified=<bool> distance=<float> threshold=30.00`

Belum tercatat nilai hasil dari percobaan baru setelah log ini ditambahkan. Hipotesis threshold terlalu ketat (cahaya, jarak, crop/orientasi berbeda antara enrollment dan login) belum terbukti. Rujuk `docs/bug.md` untuk expected/actual, bukti dan langkah diagnosis.

## Validasi yang Pernah Lulus

Terakhir dilaporkan:
- `backend-api`: `npm test` — 35/35 lulus.
- `mobile_app`: `flutter analyze` bersih; 4/4 widget test lulus setelah test 401 publik ditambahkan.
- `face-service`: `.venv/bin/python -m unittest -v` — 1 matcher synthetic test lulus.
- Health Express: `/api/v1/health` → DB up; FastAPI `/health` → `opencv-lbph-v2-strict-multipose`.

Synthetic test hanya pengujian algoritmik kecil, bukan akurasi wajah pada perangkat.

## Cara Menjalankan Lokal (Linux + Android HP)

- Express: dari `backend-api/`, `npm run dev` (port 3000, membaca `.env`; jangan tampilkan isi `.env`).
- FastAPI: dari `face-service/`, `.venv/bin/uvicorn app:app --host 0.0.0.0 --port 8001`.
- Flutter: dari `mobile_app/`, `adb reverse tcp:3000 tcp:3000`, lalu `flutter run -d 1459570531000799 --dart-define=API_URL=http://localhost:3000/api/v1`.
- Catatan terminal: pastikan cwd benar. Di percakapan sebelumnya beberapa `flutter`/`npm` command gagal karena berjalan di root repo atau subfolder salah.

## Langkah Agen Berikutnya

1. Baca log FastAPI setelah satu login wajah baru; cari `verified`, `distance`, `threshold`.
2. Jika tak ada log tersebut, pastikan `/verify` dipanggil dan cocokkan route identifier dengan NIM akun enrollment tanpa mencetak identifier ke output.
3. Jika distance lebih besar dari 30, jangan tebak threshold. Lakukan eksperimen genuine/impostor yang terkontrol (identitas harus diuji tanpa menyimpan foto permanen), atau ubah metode matching/preprocessing dan tambah regression tests.
4. Jika `verified=true` tetapi UI kembali ke login, inspeksi respons Express login, `AuthProvider.loginWithFace`, `AuthStatus`, GoRouter redirect dan error log. Navigasi success saat ini sudah memakai `context.go('/home')`.
5. Pertahankan pesan false-match di kamera dan fallback password. Jangan membuat semua wajah diterima demi menghindari alert.
6. Setelah perubahan, jalankan backend tests, Flutter analyze/widget tests, face-service tests, update checklist fase hanya untuk yang benar-benar selesai, lalu catat hasil perangkat secara jujur.

## Status Fisik yang Belum Boleh Diklaim Selesai

- Login wajah genuine berhasil setelah diagnostic logging belum diverifikasi.
- Penolakan wajah orang lain pada HP belum diuji memadai.
- Tidak ada liveness detection; foto/replay dapat menjadi risiko.
- Android Infinix X6858 sebelumnya tidak melaporkan native Face biometric melalui `local_auth`; Face kamera lokal adalah jalur demo terpisah.
