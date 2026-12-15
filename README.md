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
# admin dari CLI = admin jurusan KI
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

Dibuat oleh `npm run migrate:up && npm run seed` (`scripts/seed.js` + `db/seeds/demo.sql`). Password awal **sama dengan identifier** dan wajib diganti saat login pertama. Periode aktif: 2026/2027 Ganjil.

| Akun | Role | Data |
|---|---|---|
| `ADMKI` | Admin jurusan | Semua prodi, periode, admin prodi, jabatan dosen |
| `ADMTRPL` / `ADMMI` | Admin prodi | Hanya data prodi TRPL / MI |
| `198001012005011001` | Dosen | Kajur |
| `198502022010012002` | Dosen | Kaprodi TRPL, dosen wali TRPL 3A; koordinator kelas TRPL301 (3A, 3B) dan TRPL302 (3A) |
| `199003032015041003` | Dosen | Tim pengampu TRPL301 TRPL 3A; koordinator MI301/MI302 MI 3A |
| `199204042018032004` | Dosen | Koordinator UMM301 TRPL 3A |
| `2505101001`–`003` | Mahasiswa | TRPL 3A |
| `2505101004`–`005` | Mahasiswa | TRPL 3B |
| `2405101001`–`002` | Mahasiswa | TRPL 5A |
| `2502101001`–`003` | Mahasiswa | MI 3A |

Lupa password → `npm run reset-password -- --identifier <NIM/NIP>`.

### Alur demo

1. **Login & kriptografi** — Login salah → pesan seragam *"NIM/NIP atau password salah."* Login benar sebagai `2505101001` (password awal = NIM, lalu ganti). Tunjukkan di database bahwa password tersimpan sebagai `$argon2id$…`.
2. **Confidentiality (mahasiswa)** — Home menampilkan tugas kelas yang diikuti; Mata Kuliah menampilkan kelas semester ini (dosen + koordinator) dan Riwayat, dengan jadwal `Senin · 08:00–09:40 · A101`. Data mahasiswa lain tidak bisa dibuka (dibuktikan otomatis di `tests/db/security.db.test.js`).
3. **Integrity upload** — Buka tugas, upload file `.exe` atau PDF palsu → ditolak; upload PDF/DOCX/PPTX asli (mis. `Laporan—final.pdf`) → berhasil, riwayat bertambah.
4. **Dosen** — Logout, login `198502022010012002`. Buat tugas baru (deadline masa depan) → muncul di Home `2505101001`. Buka daftar pengumpulan → buka file mahasiswa (nama utuh, isi identik, SHA-256 dicek server). Coba hapus tugas yang sudah ada pengumpulan → *"Tugas sudah memiliki pengumpulan dan tidak dapat dihapus."*
5. **Role** — Mahasiswa tidak punya menu dosen; pemanggilan langsung endpoint dosen → 403 (test otomatis).
6. **Biometric (Face kamera lokal)** — Login Mahasiswa A → Profil → *Daftarkan Wajah* (5 pose). Logout, isi NIM, *Masuk dengan Wajah*: foto lurus → toleh sesuai arah acak → masuk. Ulangi dengan arah salah → *"Gerakan kepala tidak sesuai instruksi"*; wajah orang lain → *"Wajah tidak dikenali"*. Tunjukkan log FastAPI (`similarity`, `yaw_delta`).
7a. **Profil & foto** — Profil mahasiswa menampilkan NIM dan Program studi. Ketuk `Ganti foto` → pilih foto → foto tampil di Profil dan Dashboard. Tunjukkan bahwa foto yang tersimpan di `backend-api/uploads/profile-photos/` berukuran 512×512 tanpa EXIF/GPS (`identify -verbose` atau `exiftool`). Hapus foto → kembali ke inisial.
7. **Revokasi** — Ganti password dari Profil → keluar ke login; login wajah ditolak (data wajah dicabut) sampai daftar ulang. Profil → *Hapus Data Wajah* juga mencabut login wajah.
8. **Availability** — Matikan face service → tombol wajah hilang, login password tetap jalan. `sudo systemctl stop postgresql` → aplikasi menampilkan error state *"Terjadi gangguan pada server…"* tanpa crash; `sudo systemctl start postgresql` → normal kembali tanpa me-restart Express. Tunjukkan backup terjadwal (`crontab -l`) dan hasil uji restore di `docs/security-design.md`.
9. **Audit** — Tunjukkan `SELECT action, created_at FROM audit_logs ORDER BY id DESC LIMIT 20;` berisi `LOGIN_SUCCESS`, `LOGIN_FAILED`, `SUBMISSION_UPLOADED`, `SUBMISSION_DOWNLOADED`, `ACCESS_DENIED`, dll., tanpa password atau token.
10. **Admin jurusan** — Login `ADMKI` → Kelola › Periode Akademik: tambah 2027/2028 Ganjil (jangan diaktifkan saat demo) → Kelola › Admin Prodi: lihat ADMTRPL/ADMMI → Kelola › Jabatan Dosen: tunjuk Kaprodi MI → coba tunjuk Kaprodi TRPL lagi → *"Jabatan ini masih terisi…"*.
10b. **Kelas & tugas essay (Fase 1B)** — Login `ADMTRPL` → Kelola › Rombel › TRPL 3A › *Kelas semester ini*: kelas TRPL301/302/UMM301 sudah terbuka; buka kelas MK lain dengan pengampu + koordinator. Login `198502022010012002` → Kelas Saya (badge *Koordinator*, Rombel perwalian) → TRPL301 TRPL 3A → *Buat Tugas*: soal essay panjang + lampiran PPTX → mahasiswa `2505101001` melihat soal utuh, *Unduh lampiran*, kumpulkan PPTX → login `199003032015041003` (tim pengampu) melihat pengumpulan yang sama → `ADMTRPL` keluarkan `2505101001` dari kelas → tugas dan kelas hilang dari akun mahasiswa itu (akses langsung → 404).
10c. **Link pertemuan, pengumpulan sekali, nilai (Fase 2A)** — Dosen `198502022010012002` → Kelas Saya › TRPL301 TRPL 3A › *Pertemuan daring*: link Meet contoh sudah terisi, ubah lalu simpan → mahasiswa `2505101001` › Mata Kuliah › TRPL301 › *Buka link pertemuan*. Mahasiswa membuka *Essay: Stack dan Queue* → ketik jawaban + pilih file → *Periksa & Kirim* → buka file, centang konfirmasi → *Kirim final* → tombol kirim hilang (kirim ulang lewat API → 409 `ALREADY_SUBMITTED`). Dosen → Pengumpulan tugas itu: ringkasan *n/m mengumpulkan*, status *Belum dinilai* → buka → baca jawaban → skor `87,5` + komentar → mahasiswa melihat nilai dan komentar. `2505101002` sudah punya contoh jawaban teks bernilai 87,5.
10d. **Presensi (Fase 2B)** — Dosen `198502022010012002` → Kelas Saya › TRPL301 TRPL 3A › *Presensi*: pertemuan 1–2 contoh sudah ada (*Rekap*: `2505101001` 100%, `2505101002` 50% dengan Sakit, `2505101003` 0% dengan Izin + Alpa) → *Buka presensi* (kosongkan pertemuan → otomatis 3, 15 menit, tanpa wajah) → kode besar `123 456` → mahasiswa `2505101001` › Mata Kuliah › TRPL301 › *Presensi*: isi kode → *Hadir* → *Anda tercatat Hadir*; layar dosen memperbarui *1/n hadir* (atau tarik untuk segarkan). Kode salah 5× → percobaan ke-6 ditolak (*Terlalu banyak kode salah*). Ketuk nama mahasiswa untuk mengubah ke Izin/Sakit/Alpa → *Tutup sekarang* (yang belum mengisi = Alpa) → *Rekap*. Sesi *Wajib verifikasi wajah*: mahasiswa yang sudah mendaftarkan wajah → isi kode → *Lanjut verifikasi wajah* → foto lurus + menoleh sesuai instruksi.
10e. **Nilai akhir & IPK (Fase 3)** — Mahasiswa `2405101001` › Profil › *Transkrip*: IPK dan IPS semester 1–4 dari riwayat yang sudah disahkan; `2405101002` menunjukkan TRPL101 *diulang* (IPK memakai nilai terbaru). Dosen `198502022010012002` › Kelas Saya › TRPL301 TRPL 3A › *Nilai Akhir*: dua nilai draft sudah ada, isi `2505101003` (mis. `80,5` → B) → *Kunci & ajukan*. Beranda dosen › *Pengesahan Nilai*: TRPL301 TRPL 3B sudah menunggu → *Kembalikan ke dosen* dengan catatan → dosen memperbaiki dan mengajukan ulang → *Sahkan* → mahasiswa `2505101004` melihat *Nilai akhir* di detail MK. Nilai yang sudah disahkan: dosen *Ajukan revisi* (angka + alasan) → Kaprodi setujui → audit `GRADE_REVISED`. Admin `ADMTRPL` › Kelola › *Import Nilai Lama*: pilih `docs/contoh-import-nilai.csv` → pratinjau → *Kirim ke Kaprodi* → Kaprodi mengesahkan; file berisi baris salah menampilkan *Baris N · field: pesan* dan tombol kirim nonaktif.
10f. **Jadwal, pengumuman, kalender (Fase 4A)** — Mahasiswa `2505101001` › Beranda: *Jadwal hari ini* (hari kerja; TRPL 3A punya kuliah Senin–Jumat), pengumuman jurusan yang disematkan, *Bimbingan akademik angkatan 2025*, dan agenda terdekat (Libur Natal dan Tahun Baru, UAS) → *Kalender*. Admin `ADMTRPL` › Kelola › Rombel › TRPL 3A › kelas TRPL301 › *Jadwal*: tambah Senin 09:00–10:00 ruang `A101` → ditolak *"Ruang A101 sudah dipakai TRPL301 TRPL 3A (Senin 08:00–09:40)."*; ganti ke 09:40–11:20 ruang `B105` → ditolak *"Rina Sihombing sudah mengajar TRPL301 TRPL 3B (Senin 10:00–11:40)."*; pilih Rabu 13:00 ruang `B105` → tersimpan. Dosen `198502022010012002` › Kelas Saya › ikon *Jadwal Mingguan*; buka TRPL301 TRPL 3A › *Pengumuman kelas* › *Buat* → mahasiswa `2505101001` melihatnya di Beranda dan detail kelas, sedangkan `2505101004` (TRPL 3B) tidak. Admin `ADMKI` › Kelola › *Kalender Akademik*: tambah agenda; *Pengumuman* › **+** untuk seluruh jurusan (penerima Dosen saja → mahasiswa tidak melihatnya).
10g. **Profil, aktivitas, peringatan (Fase 4B)** — Mahasiswa `2505101001` › Profil › *Tentang & kontak* › *Ubah*: isi WA `0812-3456-7890` → tersimpan sebagai `+62 812-3456-7890`; email `salah@` ditolak. Buka Mata Kuliah › TRPL301 › *Profil Rina Sihombing* → nama bergelar, tombol *Kirim email* dan *Chat WhatsApp* (dosen pengampu). Profil yang tidak berhak melihat kontak hanya menampilkan bio dan catatan *"Kontak hanya terlihat oleh dosen pengampu atau dosen wali."* Dosen `198502022010012002` › Perwalian TRPL 3A › ketuk *Ahmad Fauzi* → kontak terlihat (dosen wali). Profil › *Aktivitas akun*: login terakhir dengan IP, *Muat lagi*. Admin `ADMKI` › Kelola › *Peringatan Keamanan*: *Login gagal berulang pada akun* (Citra Ginting, 6 kali) dan *dari satu IP* (`203.0.113.7`); admin `ADMTRPL` melihat peringatan akun saja, `ADMMI` tidak melihat keduanya (seed dibuat "kemarin": pilih 7 hari). Admin `ADMKI` › Dosen › edit Budi Nasution: isi gelar depan / jenis kelamin → tampil di detail dan profil.
10a. **Admin prodi** — Login `ADMTRPL` → menu Prodi/Periode/Admin Prodi/Jabatan tidak ada → Kelola › Rombel: TRPL 3A/3B/5A dengan semester otomatis, dosen wali → Mahasiswa › ikon *Import CSV*: file dengan NIM ganda → error per baris, Simpan nonaktif; file benar → pratinjau → *Simpan N mahasiswa* → rombel baru terbentuk. Mahasiswa MI tidak terlihat (akses langsung → 404, `ACCESS_DENIED` di audit). Nonaktifkan akun → sesi mahasiswa langsung berakhir.
11. **Bukti otomatis** — `cd backend-api && npm test` (286 test) dan `cd mobile_app && flutter test` (99 test).
