# Fase 2B — Presensi Kelas dengan Kode dan Verifikasi Wajah Opsional

Tanggal: 2026-12-14 · Status: disetujui pengguna · Lanjutan Fase 2A (`2026-12-14-fase-2a-pertemuan-pengumpulan-nilai-design.md`).

## 1. Maksud dan alasan
Dosen mencatat kehadiran per pertemuan tanpa memanggil nama satu per satu. Kehadiran harus membuktikan mahasiswa **ada di ruang kelas**: kode 6 digit hanya diumumkan di kelas (lapisan pertama, selalu aktif), dan untuk sesi penting dosen dapat mewajibkan **verifikasi wajah + liveness** agar kode yang disebar lewat chat tidak bisa dipakai teman (lapisan kedua, opsional).

## 2. Sasaran
1. Dosen pengampu membuka sesi presensi per pertemuan: kode 6 digit **tetap selama sesi**, durasi terbatas, opsi wajib wajah.
2. Mahasiswa anggota aktif mengisi kehadiran dengan kode (+ wajah bila diwajibkan), sekali per sesi.
3. Setelah sesi tutup, yang tidak mengisi = **Alpa**; dosen dapat mengubah status (Hadir/Izin/Sakit/Alpa).
4. Rekap per kelas (dosen) dan riwayat pribadi (mahasiswa) dengan persentase kehadiran.

## 3. Bukan sasaran
- Kode berganti tiap 30 detik / QR (ditolak pengguna: pilihan (a) kode tetap).
- Lokasi GPS/geofence, notifikasi push, pengajuan izin/sakit oleh mahasiswa dengan bukti surat.
- Ambang kehadiran minimal untuk ujian, ekspor rekap ke Excel/PDF (bisa fase berikut).
- Presensi dosen.

## 4. Anti-sasaran
- Mahasiswa yang tidak di kelas bisa hadir hanya dengan menekan tombol.
- Kode bisa ditebak dengan mencoba berulang.
- Mahasiswa bisa melihat kode sesi atau status mahasiswa lain.
- Kegagalan face service membuat dosen tidak bisa mencatat kehadiran sama sekali.

## 5. Keputusan pengguna
| Topik | Keputusan |
|---|---|
| Bukti kehadiran | Kode 6 digit dari dosen; verifikasi wajah + liveness **opsional per sesi** |
| Bentuk kode | **(a) Tetap selama sesi** (dibacakan/ditulis di papan) |
| Status | Hadir / Izin / Sakit / Alpa; default Alpa setelah sesi tutup |

## 6. Pendekatan yang dipertimbangkan
- Tombol "Hadir" saja — ditolak (titip absen).
- Kode berganti 30 detik — ditolak pengguna (merepotkan dosen, sinyal lemah).
- **Dipilih: kode tetap + wajah opsional**, memakai ulang alur tantangan + `/verify` face service yang sudah ada untuk login wajah.

## 7. Desain

### 7.1 Model data — migrasi 12 (`12_attendance.sql`)
- `attendance_sessions (id, class_id FK, meeting_number SMALLINT 1–32, code_hash CHAR(64), code_plain CHAR(6), require_face BOOLEAN, opened_by FK lecturers, opened_at, closes_at, closed_at NULL)`.
  - UNIQUE (`class_id`, `meeting_number`); indeks unik parsial: satu sesi **terbuka** per kelas (`closed_at IS NULL`).
  - `code_plain` disimpan agar dosen pengampu bisa melihat ulang kode selama sesi; dikosongkan (`NULL`) saat sesi ditutup. `code_hash` = SHA-256(`session_id:code`) untuk pencocokan.
  - Sesi dianggap terbuka bila `closed_at IS NULL AND now() < closes_at`; penutupan otomatis dihitung saat dibaca (tanpa cron) dan ditulis saat pertama kali terdeteksi lewat.
- `attendance_records (session_id FK CASCADE, student_id FK, status hadir|izin|sakit|alpa, method code|code_face|manual, recorded_at, updated_by FK users NULL, updated_at)`, PK (`session_id`, `student_id`).
  - Baris dibuat saat mahasiswa hadir atau dosen mengubah status. Anggota tanpa baris pada sesi yang sudah tutup = **Alpa** (dihitung saat dibaca), sehingga anggota baru/kembali tidak perlu diisi mundur.
- `attendance_attempts (session_id, student_id, attempts SMALLINT)` PK keduanya — batas percobaan kode salah.

### 7.2 Aturan
- Membuka sesi: dosen pengampu kelas; periode kelas harus aktif; tidak ada sesi lain yang masih terbuka di kelas itu (409 `SESSION_ALREADY_OPEN`); durasi 5–60 menit (bawaan 15); nomor pertemuan bawaan = terbesar + 1, boleh diubah (1–32), bentrok → 409 `MEETING_EXISTS`.
- Kode: 6 digit acak kriptografis (`crypto.randomInt`), boleh diawali 0.
- Mengisi: anggota aktif (`removed_at IS NULL`); sesi terbuka (selain itu 400 `SESSION_CLOSED`); sudah tercatat → 409 `ALREADY_RECORDED`; kode salah → 400 `INVALID_CODE` dan percobaan +1; **5 percobaan salah** → 429 `TOO_MANY_ATTEMPTS` untuk sesi itu (dosen tetap bisa menandai manual).
- Wajib wajah: mahasiswa meminta tantangan (`POST /auth/face/challenge`, sudah ada), lalu mengirim kode + `challengeId` + foto lurus + foto menoleh. Verifikasi memakai embedding wajah akun **yang sedang login** (bukan identifier dari body). Tidak punya data wajah → 400 `FACE_NOT_ENROLLED`; tidak cocok → 401 `FACE_INVALID`; liveness gagal → 401 `FACE_LIVENESS_FAILED`; face service mati → 503 `FACE_SERVICE_UNAVAILABLE`. Gagal wajah **tidak** menambah hitungan percobaan kode. Kode diperiksa lebih dulu daripada wajah.
- Dosen mengubah status kapan saja (selama atau setelah sesi) untuk anggota aktif atau anggota yang sudah punya catatan; `method = manual`, `updated_by` = dosen. Audit `ATTENDANCE_STATUS_CHANGED {studentId, from, to}`.
- Dosen dapat menutup sesi lebih awal (`ATTENDANCE_SESSION_CLOSED`) dan menghapus sesi yang keliru dibuka **selama belum ada catatan** (409 `SESSION_HAS_RECORDS`).
- Persentase kehadiran = Hadir ÷ jumlah sesi yang sudah tutup (Izin/Sakit tidak dihitung hadir, ditampilkan terpisah).
- Audit: `ATTENDANCE_SESSION_OPENED` (tanpa kode), `ATTENDANCE_RECORDED {method}`, `ATTENDANCE_CODE_FAILED`, `ATTENDANCE_SESSION_CLOSED`, `ATTENDANCE_STATUS_CHANGED`, `ATTENDANCE_SESSION_DELETED`; `ACCESS_DENIED` untuk akses di luar kelas.

### 7.3 API
Dosen (pengampu kelas; lainnya 404 + `ACCESS_DENIED`):
- `POST /lecturer/classes/:classId/attendance-sessions` `{meetingNumber?, durationMinutes?, requireFace?}` → 201 `{id, meetingNumber, code, requireFace, opensAt, closesAt}`.
- `GET /lecturer/classes/:classId/attendance-sessions` → daftar sesi `{id, meetingNumber, requireFace, openedAt, closesAt, isOpen, counts{hadir,izin,sakit,alpa,belum}}` + `openSession{…, code}` bila ada.
- `GET /lecturer/attendance-sessions/:id` → sesi (+ `code` bila terbuka) + `students[{studentId, name, nim, status|null, method, recordedAt}]` (`null` = belum mengisi, sesi masih terbuka).
- `POST /lecturer/attendance-sessions/:id/close`; `DELETE /lecturer/attendance-sessions/:id`.
- `PUT /lecturer/attendance-sessions/:id/students/:studentId` `{status}`.
- `GET /lecturer/classes/:classId/attendance-recap` → `{sessions[{id, meetingNumber, openedAt}], students[{studentId, name, nim, statuses{sessionId: status}, hadir, izin, sakit, alpa, percent}]}`.

Mahasiswa (anggota aktif; lainnya 404):
- `GET /student/classes/:classId/attendance` → `{openSession{id, meetingNumber, requireFace, closesAt, recorded: status|null}|null, history[{meetingNumber, openedAt, status}], summary{hadir, izin, sakit, alpa, percent}}`. **Tidak pernah memuat kode.**
- `POST /student/attendance-sessions/:id/check-in` — JSON `{code}` bila tanpa wajah; multipart `code`, `challengeId`, `selfie`, `selfieTurn` bila wajib wajah → 201 `{status: 'hadir', method, recordedAt}`.

### 7.4 Aplikasi
- **Dosen, detail kelas**: bagian "Presensi" dengan tombol **Buka presensi** (sheet: pertemuan ke-, durasi 5/10/15/30/60 menit, sakelar *Wajib verifikasi wajah* — bila face service mati, sakelar dinonaktifkan dengan keterangan) dan daftar sesi + ringkasan. Layar **Sesi presensi**: kode besar (`482 913`), sisa waktu (hitung mundur lokal), `n/m hadir`, daftar mahasiswa dengan status (ketuk → pilih Hadir/Izin/Sakit/Alpa), tombol **Tutup sekarang**, tarik untuk muat ulang. Layar **Rekap presensi**: per mahasiswa jumlah H/I/S/A dan persen.
- **Mahasiswa, detail kelas**: kartu **Presensi pertemuan ke-n dibuka · sisa 12 menit** dengan field kode 6 digit dan tombol **Hadir**; bila wajib wajah, setelah kode diisi tombol berubah **Lanjut verifikasi wajah** → kamera memakai alur foto lurus + menoleh yang sudah ada di login wajah. Setelah tercatat: "Anda tercatat Hadir pukul 08.03". Bagian **Riwayat presensi** dengan ringkasan persen.

## 8. Data demo
Seed: TRPL301 TRPL 3A punya dua sesi tertutup (pertemuan 1–2) dengan campuran status untuk 3 mahasiswa, agar rekap langsung terlihat. DB `sisdik` diperbarui (migrasi 12 + seed, tanpa pengosongan) **setelah izin pengguna**.

## 9. Batasan
- Waktu mengikuti server; hitung mundur di aplikasi hanya tampilan.
- Uji wajah otomatis memakai face service tiruan (mock `callFaceService`); uji nyata di HP oleh pengguna.
- Tidak ada commit otomatis; tidak `dart format` file lama.

## 10. Diserahkan ke pembuat
Tata letak detail, ikon, dan warna status mengikuti design system (Hadir = success, Izin/Sakit = amber, Alpa = danger).

## 11. Keputusan yang saya ambil (silakan dikoreksi)
- Batas 5 percobaan kode salah per mahasiswa per sesi.
- Durasi sesi 5–60 menit, bawaan 15; satu sesi terbuka per kelas.
- Alpa dihitung otomatis (tanpa baris) untuk anggota yang tidak mengisi sesi tertutup.
- Persentase = Hadir ÷ sesi tertutup; Izin/Sakit tidak menambah persen.
- Dosen bisa menghapus sesi yang keliru selama belum ada catatan.
