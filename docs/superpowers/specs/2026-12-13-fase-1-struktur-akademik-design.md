# Fase 1 — Struktur Akademik, Peran Admin Bercakupan, dan Kelas per Rombel

Status: draf untuk disetujui · 2026-12-13

## 1. Maksud dan alasan
SISDIK akan dipakai sungguhan oleh Jurusan Teknik Komputer dan Informatika (KI) Politeknik Negeri Medan, dan kelak bisa ditawarkan ke jurusan lain. Model data saat ini masih model demo:
- Hanya ada satu jenis admin yang melihat semua prodi.
- Semester mahasiswa dan MK-nya diinput **per mahasiswa** (`student_courses`), padahal satu prodi punya 150+ mahasiswa.
- Dosen dan tugas menempel ke **mata kuliah**, bukan ke kelas, sehingga TRPL 3A dan 3B dengan dosen berbeda akan berbagi tugas yang sama.
- Admin mengisi IPK, padahal IPK seharusnya berasal dari nilai dosen (Fase 3).

Fase 1 membangun fondasinya: struktur Jurusan → Prodi → Rombel, periode akademik, semester otomatis, kelas per rombel dengan beberapa dosen, admin bercakupan, jabatan dosen, dan import mahasiswa massal.

## 2. Sasaran
1. Admin prodi mengurus 150 mahasiswa per semester dengan beberapa langkah massal, bukan per orang.
2. Admin prodi **hanya** bisa melihat dan mengubah data prodinya sendiri.
3. Semester mahasiswa dihitung otomatis dari angkatan dan periode aktif.
4. Riwayat kelas mahasiswa tetap utuh walau mahasiswa pindah rombel, cuti, atau mengulang.
5. Struktur jabatan (Kajur, Sekjur, Kaprodi, Kalab) dan dosen wali tercatat, siap dipakai Fase 3 (pengesahan nilai).

## 3. Bukan sasaran Fase 1
- Nilai akhir, IPK otomatis, presensi, link daring, jadwal, pengumuman, kalender (Fase 2–4).
- KRS yang diisi mahasiswa (sistem paket per rombel).
- Banyak institusi atau multi-tenant penuh. Tabel `departments` disiapkan, tetapi baru berisi satu jurusan.
- Login selain NIP/NIM.

## 4. Anti-sasaran (gagal walau teknisnya jalan)
- Admin prodi bisa membaca atau mengubah data prodi lain lewat ID apa pun.
- Memindah rombel, mengubah status, atau menghapus sesuatu mengubah riwayat kelas atau pengumpulan tugas lama.
- Admin masih bisa mengisi IPK.

## 5. Keputusan pengguna (sudah disepakati)
- Semester: **angkatan + rombel**, dihitung otomatis. MK dipasang per rombel. Pengecualian diatur per orang.
- Admin Jurusan adalah atasan Admin Prodi. Admin Prodi hanya untuk prodinya sendiri dan tidak menyentuh IPK.
- **Satu kelas boleh lebih dari satu dosen, dengan satu dosen koordinator** (koordinator yang kelak mengisi dan mengunci nilai akhir).
- Dosen wali: satu per rombel.
- Kajur, Sekjur, Kaprodi, dan Kalab tetap role `lecturer`, ditandai dengan **jabatan**.
- Login hanya NIP/NIM.
- Prodi: D3 Manajemen Informatika, D3 Teknik Komputer, D4 Teknologi Rekayasa Perangkat Lunak, D4 Teknologi Multimedia Grafis.

## 6. Pendekatan yang dipertimbangkan
**Membedakan admin jurusan dan prodi**
- A. Satu role `admin` + kolom cakupan (jurusan / prodi tertentu), dengan penyaring cakupan di setiap query. **Dipilih**: perubahan kecil, guard `requireRole('admin')` dan test admin yang ada tetap berlaku.
- B. Dua role baru `dept_admin` dan `prodi_admin`. Ditolak: semua guard dan aplikasi mobile harus diubah, padahal penyaring prodi tetap dibutuhkan.

**Keanggotaan kelas**
- A. Anggota **disalin** dari rombel saat kelas dibuat, lalu bisa ditambah atau dikeluarkan per orang. **Dipilih**: riwayat stabil dan kasus mengulang bisa ditangani; penting karena nilai akan menjadi data resmi.
- B. Anggota dihitung langsung dari rombel saat ini. Ditolak: riwayat bisa berubah saat mahasiswa pindah rombel, dan mahasiswa yang mengulang tidak bisa dimasukkan.

## 7. Desain

### 7.1 Model data (migrasi baru, nomor 8 dan seterusnya)
| Tabel / kolom | Isi |
|---|---|
| `departments` | `id`, `code` (`KI`), `name`. Seed: Teknik Komputer dan Informatika |
| `study_programs` + kolom | `department_id`, `degree_level` (`D3`/`D4`), `max_semester` (6/8). Seed diperbarui ke 4 prodi di §5 (nama "Teknologi Multimedia Grafis" menggantikan "Teknologi Rekayasa Multimedia Grafis") |
| `academic_periods` | `id`, `start_year` (mis. 2026 = 2026/2027), `term` (`ganjil`/`genap`), `is_active` (unik parsial: hanya satu aktif), `starts_on`, `ends_on`. Label "2026/2027 Ganjil" dibentuk saat ditampilkan |
| `class_groups` (rombel) | `id`, `study_program_id`, `cohort_year`, `section` (`A`, `B`, …), `advisor_lecturer_id` (dosen wali, boleh kosong), unik (`study_program_id`, `cohort_year`, `section`). Nama tampilan seperti "TRPL 3A" **dihitung** (kode prodi + semester saat ini + section), sehingga tidak perlu diganti tiap tahun |
| `students` + kolom | `cohort_year`, `class_group_id`, `status` (`aktif`/`cuti`/`lulus`/`keluar`), `semester_adjustment` (bilangan, default 0; dikurangi saat cuti) |
| `admins` + kolom | `scope` (`department`/`study_program`), `department_id`, `study_program_id` (wajib bila scope prodi). Admin yang ada dimigrasikan menjadi admin jurusan |
| `lecturers` + kolom | `department_id`. Dosen milik jurusan dan bisa mengajar lintas prodi |
| `lecturer_positions` | `id`, `lecturer_id`, `position` (`kajur`/`sekjur`/`kaprodi`/`kalab`), `department_id` atau `study_program_id` (kajur/sekjur → jurusan; kaprodi/kalab → prodi), `starts_on`, `ends_on` (kosong = masih menjabat). Hanya boleh satu pejabat aktif per jabatan per cakupan |
| `classes` (kelas) | `id`, `course_id`, `class_group_id`, `academic_period_id`, unik ketiganya |
| `class_lecturers` | `class_id`, `lecturer_id`, `is_coordinator`. Unik parsial: tepat satu koordinator per kelas |
| `class_members` | `class_id`, `student_id`, `source` (`rombel`/`manual`), `added_at`, `removed_at` (dikeluarkan = diisi, tidak dihapus) |
| `assignments` | `course_id` diganti `class_id` (Fase 1B) |

`courses` tetap menjadi **kurikulum** (kode, nama, SKS, semester, prodi). `student_courses` dan `lecturer_courses` dihapus di akhir Fase 1B setelah datanya dipindahkan.

### 7.2 Rumus semester
`semester = (periodeAktif.start_year − cohort_year) × 2 + (term = ganjil ? 1 : 2) + semester_adjustment`
- Hasil di bawah 1 atau di atas `max_semester` prodi ditampilkan apa adanya, dengan penanda "di luar masa studi normal" agar admin memperhatikan.
- Saat mahasiswa cuti satu semester, admin mengurangi `semester_adjustment` satu dan statusnya `cuti`. Saat aktif kembali, status dikembalikan ke `aktif`.
- Fungsinya satu, dipakai backend (`src/utils/semester.js`) dan diuji tersendiri.

### 7.3 Siapa boleh apa
| Aksi | Admin Jurusan | Admin Prodi |
|---|---|---|
| Kelola prodi, periode akademik (termasuk mengaktifkan periode) | ✅ | ❌ |
| Kelola akun admin prodi | ✅ | ❌ |
| Kelola dosen (akun, aktif/nonaktif, reset password) dan jabatan dosen | ✅ | Lihat saja |
| Kelola mahasiswa, rombel, dosen wali, MK kurikulum, kelas | ✅ (semua prodi, memilih prodi) | ✅ (prodinya saja) |
| Import mahasiswa CSV | ✅ (memilih prodi) | ✅ (prodinya saja) |
| Mengisi IPK | ❌ | ❌ |

Penegakannya: middleware `loadAdminScope` setelah `requireRole('admin')` memasang `req.adminScope = { scope, departmentId, studyProgramId }`. Setiap service admin menerima scope dan menambahkan filter prodi ke query. Data di luar cakupan dijawab **404** (sesuai pola yang ada), dan dicatat sebagai `ACCESS_DENIED`. Aksi khusus jurusan dijawab **403** untuk admin prodi. Akun admin hanya dikelola admin jurusan, dan admin tidak bisa menonaktifkan dirinya sendiri.

### 7.4 Alur utama admin prodi tiap semester
1. Admin jurusan mengaktifkan periode baru. Semester semua mahasiswa langsung naik tanpa input lain.
2. Admin prodi membuka **Rombel → TRPL 3A → Kelas semester ini**. Sistem menawarkan MK kurikulum yang `semester`-nya sama dengan semester rombel. Admin mencentang MK, memilih dosen pengampu dan koordinatornya, lalu menyimpan. Untuk setiap MK dibuat satu `classes`, dan semua mahasiswa rombel yang berstatus `aktif` disalin ke `class_members` (`source = rombel`).
3. Pengecualian per orang di halaman kelas: **tambah mahasiswa** (mis. mengulang, dari rombel mana pun di prodi yang sama) atau **keluarkan** (mengisi `removed_at`).
4. Mahasiswa yang dimasukkan atau dipindah ke rombel setelah kelas dibuat otomatis ditambahkan ke kelas rombel itu di periode aktif. Keanggotaan di kelas rombel lama tetap ada sampai admin mengeluarkannya.
5. Mengubah atau melepas dosen tidak boleh membuat kelas tanpa koordinator.
6. Kelas yang sudah punya tugas atau pengumpulan tidak bisa dihapus (409), sesuai pola penjagaan riwayat saat ini.

### 7.5 Import mahasiswa CSV
- `POST /admin/students/import` dengan multipart CSV maksimal 1 MB / 1000 baris, dan `dryRun=true|false`.
- Kolom: `nim,nama,angkatan,rombel` (rombel = section, mis. `A`), lalu `email` opsional (dipakai Fase 4). Prodi diambil dari cakupan admin prodi; admin jurusan wajib mengirim `studyProgramId`.
- Semua baris divalidasi dulu: NIM unik (di file dan di database), angkatan wajar, format. `dryRun` mengembalikan ringkasan dan daftar error per baris tanpa menyimpan. Simpan bersifat **semua atau tidak sama sekali** dalam satu transaksi.
- Rombel yang belum ada dibuat otomatis. Password awal = NIM, wajib diganti (`must_change_password`), dengan hash Argon2id dari `src/utils/password.js`.
- Satu event audit `ADMIN_STUDENTS_IMPORTED` (jumlah baris, prodi; tanpa daftar NIM).
- Logika parse/validasi dipisah ke `src/modules/admin/studentImport.js` dan dipakai ulang oleh `scripts/import-users.js`.

### 7.6 Sisi dosen dan mahasiswa (Fase 1B)
- **Mahasiswa**: "Mata Kuliah Saya" menampilkan kelas tempat ia menjadi anggota aktif di periode aktif, serta riwayat per periode. Tugas diambil lewat kelas.
- **Dosen**: "Kelas Saya" menampilkan kelas tempat ia mengajar di periode aktif, dengan label "Koordinator" bila berlaku. Semua dosen pengampu bisa membuat, mengedit, dan menghapus tugas di kelasnya. Pengumpulan bisa dilihat semua dosen pengampu.
- Penyaring kepemilikan berpindah dari `student_courses`/`lecturer_courses` ke `class_members` (`removed_at IS NULL`)/`class_lecturers`. Aturan 404 dan `ACCESS_DENIED` tetap.
- Dosen wali (rombel yang ia walikan) mendapat daftar mahasiswa rombel itu. Presensi dan nilai menyusul di fase berikutnya.

### 7.7 Penghapusan IPK oleh admin
- `gpa` dihapus dari skema create/update mahasiswa dan dari form mobile. Bila dikirim, diabaikan (sesuai pola field terlarang yang ada).
- Kolom `students.gpa` tetap ada sampai Fase 3 dan tampil read-only.

### 7.8 Aplikasi mobile (admin)
Layar baru atau berubah, mengikuti design system di `docs/DESIGN_SYSTEM.md`:
- Admin jurusan: **Periode akademik**, **Admin prodi**, **Jabatan dosen**, serta pemilih prodi di layar data prodi.
- Admin prodi dan jurusan: **Rombel** (daftar, form, dosen wali), **Kelas rombel** (pasang MK + dosen + koordinator), **Detail kelas** (anggota, tambah/keluarkan), **Import CSV** (pilih file → pratinjau error → simpan).
- Dihapus: layar MK per semester per mahasiswa (`semester_courses_screen.dart`) dan input IPK.

### 7.9 Audit
Event baru dengan pola `adminAudit` di `src/modules/admin/helpers.js`: `ADMIN_PERIOD_ACTIVATED`, `ADMIN_CLASS_GROUP_*`, `ADMIN_CLASS_*`, `ADMIN_CLASS_MEMBER_ADDED/REMOVED`, `ADMIN_POSITION_*`, `ADMIN_SCOPE_ACCOUNT_*`, `ADMIN_STUDENTS_IMPORTED`. Tanpa password atau daftar NIM massal.

### 7.10 Tugas essay dan lampiran dosen (ditambahkan ke 1B, keputusan pengguna 2026-12-13)
- Tugas = **judul + soal/instruksi (teks panjang, maks 20.000 karakter) + lampiran opsional + deadline**. Kolom `assignments.description` dipakai sebagai teks soal; di aplikasi berlabel "Soal / instruksi". Tidak ada penilaian otomatis.
- Lampiran dosen: satu file per tugas, **PDF, DOCX, atau PPTX**, maks 10 MB, dicek ekstensi + MIME + magic bytes (pola `validateFile` yang ada). Disimpan dengan nama acak di `uploads/assignment-attachments/`; nama asli, ukuran, dan SHA-256 di kolom `assignments.attachment_*`. Bisa diganti atau dihapus oleh dosen pengampu kelas.
- Mahasiswa anggota kelas melihat soal dan mengunduh lampiran; bukan anggota → 404 + `ACCESS_DENIED`.
- Pengumpulan mahasiswa tetap file, dan kini juga menerima **PPTX** (selain PDF, DOCX, ZIP).
- Audit: `ASSIGNMENT_ATTACHMENT_UPLOADED`, `ASSIGNMENT_ATTACHMENT_REMOVED`, `ASSIGNMENT_ATTACHMENT_DOWNLOADED`.

## 8. Pembagian kerja
- **1A — Struktur dan admin**: migrasi §7.1 kecuali perubahan `assignments`, rumus semester, cakupan admin, periode, rombel, jabatan, dosen wali, import CSV, penghapusan IPK admin, dan layar admin.
- **1B — Kelas**: `classes`/`class_lecturers`/`class_members`, alur §7.4, pemindahan tugas ke kelas, pemindahan data lama, modul mahasiswa/dosen §7.6, layar admin kelas, lalu penghapusan `student_courses`/`lecturer_courses`, ditambah tugas essay + lampiran dosen (§7.10).

## 8a. Data demo (keputusan pengguna)
**Mulai bersih.** Database demo `sisdik` dibackup dulu (`scripts/backup.sh`), lalu data demo diganti seed baru yang sesuai model ini (`db/seeds/demo.sql` + `scripts/seed.js`): 1 jurusan, 4 prodi, periode aktif, beberapa rombel, admin jurusan dan admin prodi, dosen dengan jabatan, mahasiswa contoh, dan (Fase 1B) kelas serta tugas. Migrasi tetap harus bisa dijalankan di database kosong, tetapi **tidak** mengonversi data demo lama.

## 9. Batasan
- PostgreSQL 18, migrasi `node-pg-migrate` (SQL) dengan bagian Down. Express + zod, Flutter + Provider.
- Semua test yang ada harus tetap lulus atau diperbarui sesuai model baru. Test DB baru wajib untuk: cakupan admin (admin prodi A ke data prodi B → 404/403), rumus semester (ganjil/genap, cuti, di luar masa studi), salin anggota, koordinator tunggal, import semua-atau-tidak, dan riwayat tetap saat pindah rombel.
- Tidak ada auto-commit; pengguna melakukan commit sendiri.

## 10. Diserahkan ke pembuat
Nama endpoint dan layout layar mengikuti pola yang ada, urutan migrasi, dan pembagian file service.

## 11. Keputusan yang saya ambil (silakan dikoreksi)
- Nama rombel dihitung, tidak disimpan ("TRPL 3A" otomatis menjadi "TRPL 5A" dua periode kemudian).
- Cuti ditangani dengan `semester_adjustment`.
- Admin yang ada sekarang menjadi admin jurusan.
- Hanya mahasiswa berstatus `aktif` yang disalin saat kelas dibuat.
- Mahasiswa yang mengulang hanya bisa ditambahkan dari prodi yang sama.
- Kelas yang sudah punya tugas tidak bisa dihapus.
