# Catatan Bug — Face Recognition Lokal

> **Update 2026-12-01 — terselesaikan:** LBPH diganti OpenCV YuNet + SFace (ambang 0,50) ditambah liveness tantangan toleh kiri/kanan. Uji HP: pemilik berhasil login, wajah teman dan foto di layar ditolak. Isi di bawah adalah catatan historis masa LBPH; status terkini ada di `docs/progres.md` dan `docs/security-design.md`.

**Status:** Belum terselesaikan; perlu diagnosis dan uji pada perangkat fisik  
**Terakhir diperbarui:** 2026-12-01  
**Fase:** Phase 5B — Face berbasis kamera lokal

## Ringkasan Masalah

Pengguna mendaftarkan wajah dengan lima capture pose, logout, memasukkan NIM pada layar login, lalu memilih **Masuk dengan Wajah (Tanpa Password — Demo Lokal)**. Aplikasi menampilkan alert **“Wajah tidak dikenali. Gunakan password.”** dan login Face tidak menghasilkan sesi. Password login tetap tersedia.

Sebelumnya juga pernah dilaporkan kebalikannya: wajah yang berbeda dapat login ketika threshold LBPH masih longgar. Jadi sistem sempat memiliki dua masalah kualitas keputusan: false reject untuk pengguna terdaftar dan false accept untuk pengguna lain.

## Ekspektasi

1. Enrollment menerima lima sampel yang terdeteksi, menyimpan template wajah akun tersebut, dan mengonfirmasi status enrollment.
2. Ketika pemilik akun mengambil selfie login dan mengisi NIM akun yang sama, service mengembalikan `verified: true`, backend membuat sesi/JWT baru, dan aplikasi masuk ke `/home`.
3. Jika selfie tidak cocok, aplikasi tetap di layar verifikasi serta menampilkan pesan fallback; penolakan login publik tidak boleh dianggap sesi terlindungi yang kedaluwarsa.
4. Wajah orang lain tidak boleh lolos hanya karena service berhasil memproses request.

## Fakta yang Sudah Diverifikasi

- Face service lokal menggunakan OpenCV LBPH dan berjalan pada port 8001; `/health` terakhir merespons `opencv-lbph-v2-strict-multipose`.
- Express API `/api/v1/health` terakhir menunjukkan DB `up`.
- Log Face service mencatat enrollment `/enroll` dengan HTTP 200 dan sejumlah request `/verify` dengan HTTP 200.
- HTTP 200 dari `/verify` **hanya berarti request berhasil diproses**. Hasil verifikasi ada pada field response `verified`; HTTP 200 tidak membuktikan wajah cocok.
- Response `verified: false` dipetakan backend menjadi HTTP 401 generik `FACE_INVALID`; endpoint tidak mengembalikan jarak LBPH kepada Flutter.
- Matcher saat ini menggunakan threshold `30`, normalisasi histogram, crop wajah, dan label terpisah untuk tiap pose.
- Threshold sebelumnya `90` pernah menghasilkan penerimaan yang terlalu luas. Karena risiko false-accept, threshold diturunkan ke `30`.
- Ada uji sintetis kecil yang memastikan satu sampel terdaftar diterima dan satu input sintetis berbeda ditolak. Ini bukan uji akurasi wajah dunia nyata dan tidak dapat menetapkan threshold yang benar.
- Flutter mengabaikan 401 dari endpoint login publik untuk mencegah dialog session-expired. Navigasi setelah sukses Face memakai `context.go('/home')`.
- Backend 35/35 test dan Flutter analyze/4 widget test terakhir lulus. Uji-uji tersebut tidak membuktikan akurasi matcher pada wajah/perangkat pengguna.

## Diagnosis yang Belum Terbukti

**Hipotesis utama:** threshold `30` terlalu ketat untuk selfie login yang diproses berbeda dari enrollment. Perbedaan pencahayaan, eksposur, jarak, ukuran wajah, rotasi/orientasi, ekspresi, crop cascade, dan kompresi dapat menaikkan distance LBPH meskipun orangnya sama. LBPH juga bukan embedding face-recognition modern; lima crop berlabel berbeda tetap bukan model identitas terlatih yang kuat.

Log saat ini sebelumnya hanya menampilkan status HTTP. Face service telah ditambahkan log lokal minimal berupa `verified`, `distance`, dan `threshold` (tanpa foto, NIM, atau template) untuk percobaan berikutnya. Belum ada hasil distance yang tercatat sesudah penambahan diagnostik, jadi hipotesis threshold belum dibuktikan.

## Asumsi yang Dipakai

- Pengguna memasukkan NIM yang sama dengan akun yang enrollment-nya dibuat.
- Enrollment benar-benar selesai dan mendapat respons sukses dari Express; membuka menu enrollment saja belum membuktikan template tersimpan.
- Data enrollment dan login tersimpan pada database yang sama dan face-service yang sama.
- FastAPI menjalankan source terbaru; restart wajib setelah mengubah `face-service/app.py`.
- Kamera yang digunakan adalah kamera depan, tetapi orientasi dan crop still capture bisa berbeda dari yang terlihat pada preview.
- Endpoint `/verify` HTTP 200 bukan indikator hasil cocok.
- Implementasi kamera lokal adalah MVP/demo, bukan Android Face Unlock, tidak punya liveness detection, dan tidak aman untuk dijadikan satu-satunya faktor autentikasi produksi.

## Langkah Diagnosis Berikutnya

1. Pastikan aplikasi/Express dan FastAPI aktif. Face service: `GET http://127.0.0.1:8001/health`; Express: `GET http://127.0.0.1:3000/api/v1/health`.
2. Lakukan satu kali login wajah dengan NIM akun enrollment yang tepat.
3. Periksa terminal FastAPI untuk baris `Hasil pencocokan wajah: verified=... distance=... threshold=...`. Jangan meminta atau menyimpan foto pengguna.
4. Interpretasi:
   - `verified=false` dan `distance > 30`: masalah matcher/threshold/preprocessing kemungkinan besar; ukur beberapa sampel genuine serta impostor sebelum memilih threshold.
   - Error deteksi wajah: masalah capture/detector; lihat detail respons FastAPI.
   - `verified=true` tetapi aplikasi tidak pindah ke Home: telusuri Express session/JWT dan Flutter `AuthProvider`/GoRouter.
   - Tidak ada request `/verify`: telusuri tombol, NIM yang diteruskan ke route `/face`, kamera, dan koneksi device.
5. Uji satu orang terdaftar dan beberapa orang berbeda dalam kondisi capture yang sama. Jangan menaikkan threshold hanya untuk membuat demo “berhasil” tanpa uji false-accept.
6. Bila memerlukan autentikasi yang dapat dipercaya, hentikan penggunaan LBPH lokal sebagai faktor tunggal; pakai native biometric Android yang benar-benar tersedia atau layanan face-recognition dengan deteksi liveness dan evaluasi keamanan yang sesuai.

## File Terkait

- `face-service/app.py` — deteksi wajah, normalisasi, matcher LBPH, threshold, log diagnostik.
- `backend-api/src/modules/auth/service.js` — pemilihan template menurut NIM, panggilan `/verify`, pemetaan hasil ke sesi/401.
- `mobile_app/lib/features/auth/face_camera_screen.dart` — capture enrollment/login dan tampilan error.
- `mobile_app/lib/providers/auth_provider.dart` — panggilan endpoint dan update auth state.
- `mobile_app/lib/core/api_client.dart` — pengecualian 401 login publik dari session-expired interceptor.
- `mobile_app/lib/routes/app_router.dart` — redirect route terautentikasi.
