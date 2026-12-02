# SISDIK

SISDIK adalah MVP aplikasi mobile sistem informasi akademik berbasis Flutter, Express.js, dan PostgreSQL.

## Prasyarat

- Node.js LTS
- PostgreSQL dan `psql`
- Flutter stable beserta Android SDK
- JDK 17
- Kabel USB untuk perangkat Android fisik

## 1. Database

Buat dua database lokal:

```bash
psql -U postgres -c "CREATE DATABASE sisdik;"
psql -U postgres -c "CREATE DATABASE sisdik_test;"
```

## 2. Backend

```bash
cd backend-api
npm install
cp .env.example .env
```

Isi `backend-api/.env`:

```env
NODE_ENV=development
PORT=3000
DATABASE_URL=postgres://postgres:PASSWORD@localhost:5432/sisdik
JWT_SECRET=rahasia-acak-minimal-32-karakter
LOGIN_RATE_LIMIT_ENABLED=false
```

Jika password PostgreSQL mengandung karakter khusus, URL-encode sebelum dipakai.

Jalankan migrasi:

```bash
npm run migrate:up
npm run dev
```

Cek server:

```bash
curl http://localhost:3000/api/v1/health
```

Respons sehat:

```json
{"data":{"status":"ok","db":"up"}}
```

Untuk database uji, timpa URL hanya untuk proses migrasi:

```bash
DATABASE_URL=postgres://postgres:PASSWORD@localhost:5432/sisdik_test npm run migrate:up
```

Jangan jalankan operasi data seperti migrasi atau seed sebelum memastikan database target benar.

## 3. Membuat akun

Password awal di-hash Argon2id dan akun dibuat dengan `must_change_password=true`:

```bash
# Argumen dipisah spasi (--role student), bukan --role=student
npm run create-user -- --role student --identifier 2301001 --name "Budi Mahasiswa" --password Awal12345 --program "Teknik Komputer"
npm run create-user -- --role lecturer --identifier 19800101 --name "Dosen Demo" --password Awal12345
# Admin pertama (akun mahasiswa/dosen berikutnya bisa dibuat admin dari aplikasi; password awal = NIM/NIP)
npm run create-user -- --role admin --identifier admin01 --name "Admin Akademik" --password Awal12345
```

Import CSV:

```bash
npm run import-users -- users.csv
```

Format CSV (kolom `program` opsional, hanya mahasiswa):

```csv
role,identifier,name,password,program
student,2301002,Siti Mahasiswa,Awal12345,Manajemen Informatika
lecturer,19800102,Dosen Dua,Awal12345,
```

`--program` / kolom `program` menerima kode atau nama prodi di tabel `study_programs` (awal: `MI`, `TK`, `TRPL`, `TRMG`). Mahasiswa tidak dapat mengubah prodi, MK, atau IPK; admin mengaturnya dari aplikasi (menu Kelola).

## 4. Flutter

```bash
cd mobile_app
flutter pub get
flutter test
flutter run --dart-define=API_URL=http://localhost:3000/api/v1
```

## 5. Perangkat Android fisik

1. Aktifkan USB debugging.
2. Sambungkan perangkat dan pastikan muncul pada `adb devices`.
3. Jalankan backend, lalu:

```bash
adb reverse tcp:3000 tcp:3000
```

4. Jalankan aplikasi:

```bash
cd mobile_app
flutter run --dart-define=API_URL=http://localhost:3000/api/v1
```

Untuk WiFi tanpa adb reverse, pakai alamat IP laptop pada jaringan yang sama:

```bash
flutter run --dart-define=API_URL=http://192.168.1.10:3000/api/v1
```

## Pengujian

```bash
cd backend-api
npm test          # butuh PostgreSQL menyala; migrasi otomatis ke sisdik_test, data uji di-rollback
npm run test:db   # hanya test yang memakai database (tests/db)

cd ../mobile_app
flutter analyze
flutter test
```

## Backup dan Restore

Kedua script membaca `DATABASE_URL` dari `backend-api/.env` bila belum diset. Backup disimpan di `/mnt/data/Polmed/mobiledev/database_backup` (partisi berbeda dari data PostgreSQL di `/var/lib/postgresql`, di luar repo); ubah dengan `BACKUP_DIR`.

```bash
cd backend-api
./scripts/backup.sh                                   # → database_backup/sisdik-<waktu>.dump + uploads-<waktu>.tar.gz
psql "$(grep ^DATABASE_URL .env | cut -d= -f2-)" -c "CREATE DATABASE sisdik_restore_test;"   # sekali saja
./scripts/restore.sh /mnt/data/Polmed/mobiledev/database_backup/sisdik-<waktu>.dump
```

`restore.sh` hanya mau menulis ke database berakhiran `_restore_test` (default `sisdik_restore_test`), lalu menampilkan jumlah baris tabel utama hasil restore dan database sumber untuk dibandingkan.

Cron mingguan, setiap Minggu 20:00 (`crontab -e`):

```cron
0 20 * * 0 /mnt/data/Polmed/mobiledev/sisdik/backend-api/scripts/backup.sh >> /mnt/data/Polmed/mobiledev/database_backup/backup.log 2>&1
```
## Skenario Demo

Urutan demo penuh untuk menunjukkan CIA Triad, kriptografi, dan biometric. Jalankan dari awal sampai akhir di HP fisik.

### Persiapan (4 terminal)

```bash
# 1. Backend
cd backend-api && npm run dev
# 2. Face service lokal
cd face-service && .venv/bin/uvicorn app:app --host 0.0.0.0 --port 8001
# 3. Port HP → laptop
adb reverse tcp:3000 tcp:3000
# 4. Aplikasi
cd mobile_app && flutter run --dart-define=API_URL=http://localhost:3000/api/v1
```

Cek: `curl localhost:3000/api/v1/health` → `ok/db up`, `curl localhost:8001/health` → model `opencv-yunet-sface-v3`.

### Akun demo (database `sisdik`)

| Akun | Role | Data |
|---|---|---|
| `2301001` | Mahasiswa A | Mengambil IF101, IF201, IF301 |
| `2405102085` | Mahasiswa B | Mengambil IF101, IF201, IF301 |
| `19800202` | Dosen | Mengampu IF101, IF201, IF301 (seed `demo.sql`) |
| `admin01` | Admin | Dibuat dengan `create-user --role admin` (bagian 3) |

Password tidak ditulis di repo. Akun baru dibuat dengan `create-user` (bagian 3) dan wajib ganti password saat login pertama; lupa password → `npm run reset-password -- --identifier <NIM/NIP>`.

### Alur demo

1. **Login & kriptografi** — Login salah → pesan seragam *"NIM/NIP atau password salah."* Login benar sebagai Mahasiswa A. Tunjukkan di database bahwa password tersimpan sebagai `$argon2id$…`.
2. **Confidentiality (mahasiswa)** — Home menampilkan tugas MK yang diambil; Courses menampilkan jadwal `Senin · 08:00–09:40 · A101`. Data mahasiswa lain tidak bisa dibuka (dibuktikan otomatis di `tests/db/security.db.test.js`).
3. **Integrity upload** — Buka tugas, upload file `.exe` atau PDF palsu → ditolak; upload PDF asli (mis. `Laporan—final.pdf`) → berhasil, riwayat bertambah.
4. **Dosen** — Logout, login `19800202`. Buat tugas baru (deadline masa depan) → muncul di Home Mahasiswa A. Buka daftar pengumpulan → buka file mahasiswa (nama utuh, isi identik, SHA-256 dicek server). Coba hapus tugas yang sudah ada pengumpulan → *"Tugas sudah memiliki pengumpulan dan tidak dapat dihapus."*
5. **Role** — Mahasiswa tidak punya menu dosen; pemanggilan langsung endpoint dosen → 403 (test otomatis).
6. **Biometric (Face kamera lokal)** — Login Mahasiswa A → Profil → *Daftarkan Wajah* (5 pose). Logout, isi NIM, *Masuk dengan Wajah*: foto lurus → toleh sesuai arah acak → masuk. Ulangi dengan arah salah → *"Gerakan kepala tidak sesuai instruksi"*; wajah orang lain → *"Wajah tidak dikenali"*. Tunjukkan log FastAPI (`similarity`, `yaw_delta`).
7a. **Profil & foto** — Profil mahasiswa menampilkan NIM, Program studi, IPK. Ketuk `Ganti foto` → pilih foto → foto tampil di Profil dan Dashboard. Tunjukkan bahwa foto yang tersimpan di `backend-api/uploads/profile-photos/` berukuran 512×512 tanpa EXIF/GPS (`identify -verbose` atau `exiftool`). Hapus foto → kembali ke inisial.
7. **Revokasi** — Ganti password dari Profil → keluar ke login; login wajah ditolak (data wajah dicabut) sampai daftar ulang. Profil → *Hapus Data Wajah* juga mencabut login wajah.
8. **Availability** — Matikan face service → tombol wajah hilang, login password tetap jalan. `sudo systemctl stop postgresql` → aplikasi menampilkan error state *"Terjadi gangguan pada server…"* tanpa crash; `sudo systemctl start postgresql` → normal kembali tanpa me-restart Express. Tunjukkan backup terjadwal (`crontab -l`) dan hasil uji restore di `docs/security-design.md`.
9. **Audit** — Tunjukkan `SELECT action, created_at FROM audit_logs ORDER BY id DESC LIMIT 20;` berisi `LOGIN_SUCCESS`, `LOGIN_FAILED`, `SUBMISSION_UPLOADED`, `SUBMISSION_DOWNLOADED`, `ACCESS_DENIED`, dll., tanpa password atau token.
10. **Admin** — Login `admin01` → Kelola › Prodi: tambah prodi → Kelola › Mata Kuliah: tambah MK prodi itu (semester 1) dan MK `Umum`, tambahkan dosen pengampu → Kelola › Mahasiswa: tambah mahasiswa baru (prodi, IPK) → detail › `Atur semester` (semester 1, tahun akademik) → Simpan. Logout, login mahasiswa baru dengan **password = NIM** → wajib ganti password → Mata Kuliah menampilkan MK yang diatur admin. Coba lepas MK yang sudah ada pengumpulan → ditolak; nonaktifkan akun → sesi mahasiswa langsung berakhir.
11. **Bukti otomatis** — `cd backend-api && npm test` (167 test) dan `cd mobile_app && flutter test` (74 test).
