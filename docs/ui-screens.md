# Instruksi untuk GitHub Copilot — SISDIK

SISDIK adalah aplikasi mobile sistem informasi akademik untuk mahasiswa dan dosen.
Ini **MVP untuk tugas/demonstrasi**, bukan aplikasi produksi. Monorepo: Flutter + Express.js + PostgreSQL.

## Dokumen rujukan
Selalu baca `docs/progress.md` dan file fase aktif. Dokumen lain dibaca **hanya bagian yang relevan** dengan tugas (yang disebut di prompt atau di file fase), jangan memuat semuanya setiap kali:
1. `docs/context.md` — konteks, keputusan teknis, konvensi kode.
2. `docs/progress.md` — status terkini, cari fase yang sedang aktif.
3. `docs/phases/phase-N-*.md` — fase aktif (daftar tugas + kriteria selesai).
4. `docs/prd-addendum.md` — keputusan yang melengkapi PRD.
5. `docs/database-design.md` dan `docs/api-documentation.md` — kontrak data dan API.
6. `docs/ui-screens.md` — rancangan layar Flutter (wajib untuk setiap pekerjaan UI).

Urutan prioritas jika ada konflik: `docs/prd-addendum.md` > `docs/requirements.md` (PRD asli).

## Alur kerja
- Kerjakan **hanya fase aktif**. Jangan melompat ke fase berikutnya.
- Kerjakan per fitur kecil, dari database sampai UI, lalu uji.
- Setelah selesai satu tugas: centang di file fase dan perbarui `docs/progress.md`.
- Endpoint baru atau yang berubah wajib dicatat di `docs/api-documentation.md`.
- Jika ada hal yang tidak jelas atau di luar scope, **tanyakan**, jangan berasumsi.
- Jangan menambah fitur di luar PRD (lihat daftar Out of Scope di `docs/context.md`).
- **Penutup setiap tugas (otomatis, tidak perlu diminta di prompt):** sebutkan file yang dibuat/diubah, beri perintah uji, centang tugas di file fase, dan update `docs/progress.md`.
- Perintah yang mengubah data atau database (`migrate`, `seed`, backup, restore) **jangan dijalankan sendiri**; berikan perintahnya.
- Prompt bertanda `[Ask]` (tinjau, rencana, verifikasi, review) hanya melaporkan: **jangan mengubah file**.

## Struktur
- `backend-api/` — Express.js, struktur `src/modules/<modul>/{routes,controller,service,schema}.js`
- `mobile_app/` — Flutter, struktur `lib/{core,config,data,models,services,providers,routes,features}`
- `docs/` — dokumentasi

## Aturan backend
- JavaScript (CommonJS), async/await, tanpa ORM, driver `pg`.
- **Selalu** query parameterized (`$1, $2`). Dilarang menyusun SQL dengan string concatenation.
- Validasi semua input dengan `zod` di layer `schema.js`.
- Identitas dan role pengguna **hanya** dari JWT yang sudah diverifikasi (`req.user`), tidak pernah dari body/query/params.
- Setiap endpoint privat: `authenticate` → `requireRole(...)` → `requirePasswordChanged`.
- Cek kepemilikan data di query (misal `WHERE student_id = $1`), bukan hanya di UI.
- Password: Argon2id, hanya di backend. Jangan pernah log password, hash, atau token.
- Format respons dan error mengikuti `docs/context.md` bagian "Konvensi API".
- **Skema database hanya diubah lewat file migrasi baru** di `backend-api/db/migrations/` (format `-- Up Migration` / `-- Down Migration`, panduan di bagian "Migrasi" pada `docs/database-design.md`). Jangan mengedit migrasi yang sudah dijalankan, jangan mengubah tabel langsung lewat `psql`, dan jangan memasukkan seed data ke dalam migrasi. Setelah skema berubah, perbarui `docs/database-design.md`.
- Komentar kode dalam Bahasa Indonesia.

## Aturan Flutter
- State management: `provider`. Routing: `go_router`. HTTP: `dio` (satu instance di `core/`).
- Token disimpan di `flutter_secure_storage`, bukan SharedPreferences.
- Base URL dari `--dart-define=API_URL=...`, jangan hardcode.
- UI: Clean & Minimalist, Light Mode saja, warna dan font sesuai `docs/context.md`.
- Layar **harus mengikuti `docs/ui-screens.md`** (ID layar, urutan komponen, state, teks). Pakai widget bersama di `lib/core/widgets/`, jangan membuat ulang. Jika perlu menyimpang, tanyakan dan perbarui dokumen itu.
- Tanpa badge. Wajib ada skeleton loading, error state, dan empty state untuk setiap data dari API.
- Tidak ada animasi besar tanpa persetujuan.
- Jangan menaruh logika keamanan/otorisasi di Flutter sebagai satu-satunya lapisan.
- Komentar kode dalam Bahasa Indonesia.

## Keamanan (tidak boleh dilanggar)
- Dilarang SHA-256 atau hash cepat untuk password. Gunakan Argon2id.
- Jangan commit `.env`, file di `backend-api/uploads/`, atau kredensial.
- Upload file wajib divalidasi tipe dan ukuran di backend.
- Mahasiswa tidak boleh mengubah IPK, NIM, atau mata kuliah, lewat endpoint mana pun.

## Mahasiswa — Phase 3

Aturan bersama:
- Light mode; warna, font, dan spasi memakai token Design System v2 (`docs/context.md` §8, `docs/DESIGN_SYSTEM.md`), bukan hex mentah.
- Tidak memakai badge. Status ditampilkan sebagai ikon + teks berwarna (tidak hanya warna).
- Setiap data API memakai skeleton saat loading, tombol "Coba lagi" pada error, dan empty state yang relevan.

### S1 — Home
Urutan komponen:
1. AppBar berjudul `Home`.
2. Daftar kartu tugas maksimal sesuai respons API.
3. Setiap kartu menampilkan kode/nama MK, judul tugas, deadline, dan status teks (deskripsi hanya di S4, sejak Design System v2).
4. Ketuk kartu membuka S4 Detail Tugas.
- Loading: skeleton kartu.
- Error: `Terjadi kesalahan. Coba lagi.` beserta tombol `Coba lagi`.
- Empty: judul `Tidak ada tugas untuk saat ini.` dan deskripsi `Belum ada tugas yang perlu ditinjau.`

### S2 — Courses
Urutan komponen:
1. AppBar berjudul `Courses`.
2. Daftar dikelompokkan per `semester`, masing-masing dengan istilah akademik dari API.
3. Setiap kartu MK menampilkan kode, nama, dan SKS.
4. Ketuk kartu membuka S3 Detail Mata Kuliah.
- Loading: skeleton kelompok dan kartu.
- Error: tombol `Coba lagi`.
- Empty: `Belum ada mata kuliah yang diambil.`

### S3 — Detail Mata Kuliah
Urutan komponen:
1. AppBar dengan nama atau kode MK.
2. Informasi kode, nama, dosen pengampu, SKS, dan semester.
3. Bagian `Jadwal` berisi hari, jam, dan ruang untuk setiap sesi.
4. Bagian `Tugas` berisi daftar tugas MK beserta deadline dan status teks.
5. Ketuk tugas membuka S4 Detail Tugas.
- Loading: skeleton pada seluruh bagian.
- Error: tombol `Coba lagi`.
- Empty jadwal/tugas: pesan relevan tanpa badge.

### S4 — Detail Tugas
Urutan komponen:
1. AppBar berjudul `Detail Tugas`.
2. Kode/nama MK, judul tugas, deskripsi, deadline, dan status teks.
3. Bagian `Riwayat Pengumpulan` berisi nama file, waktu pengumpulan, ukuran, dan penanda versi terbaru sebagai teks.
4. Tombol `Pilih File`.
5. Setelah file dipilih, tampilkan nama file dan ukuran.
6. Tombol `Kirim`.
- Jenis diizinkan: PDF, DOCX, ZIP; maksimal 10 MB.
- Validasi file di klien hanya untuk kenyamanan dan tetap diverifikasi oleh backend.
- Sebelum kirim, tampilkan dialog konfirmasi berisi nama file.
- Setelah konfirmasi, tampilkan progres upload dan tombol kirim dinonaktifkan.
- Setelah berhasil, muat ulang detail/riwayat dan tampilkan status `Sudah dikumpulkan`.
- Loading: skeleton.
- Error: pesan backend yang aman dan tombol `Coba lagi` bila pengambilan gagal.
- Empty riwayat: `Belum ada file dikumpulkan.`

### S5 — Profile
Urutan komponen:
1. AppBar berjudul `Profile`.
2. Nama, NIM, dan IPK dua angka desimal.
3. Bagian `Riwayat Perubahan Password` dari `/me/password-histories`.
4. Tombol `Ganti Password` menuju layar perubahan password.
5. Bagian biometric placeholder menyatakan `Biometric` dan `Belum dikonfigurasi` tanpa fungsi pada Phase 3.
6. Tombol `Keluar`.
- Ketuk Keluar membuka dialog konfirmasi.
- Loading/error/empty mengikuti aturan bersama.

### S6 — Loading, Error, dan Empty
Gunakan widget bersama `SkeletonCard`, `ErrorState`, dan `EmptyState`. Skeleton dipakai saat API berjalan, bukan placeholder statis.

### S7 — Bottom Navigation
Navigasi tetap: `Home`, `Courses`, `Profile`. Tidak memakai tab atau badge tambahan untuk status tugas.

## Dosen (Phase 4)

### L1 — Home Dosen
Urutan komponen:
1. AppBar berjudul `Home`.
2. Daftar tugas yang dibuat dosen, maksimal sesuai respons API.
3. Setiap kartu menampilkan kode/nama MK, judul tugas, deadline, dan jumlah pengumpulan sebagai teks.
4. Ketuk kartu membuka L4 Daftar Pengumpulan.
- Loading: skeleton kartu.
- Error: `Terjadi kesalahan. Coba lagi.` beserta tombol `Coba lagi`.
- Empty: `Belum ada tugas yang dibuat.` dan deskripsi `Buat tugas dari mata kuliah yang Anda ampu.`

### L2 — Courses Dosen
Urutan komponen:
1. AppBar berjudul `Courses`.
2. Daftar MK yang diampu beserta kode, nama, SKS, dan jadwal.
3. Ketuk kartu membuka L3 Detail Mata Kuliah.
- Loading: skeleton kartu.
- Error: tombol `Coba lagi`.
- Empty: `Belum ada mata kuliah yang diampu.`

### L3 — Detail Mata Kuliah Dosen
Urutan komponen:
1. AppBar dengan nama atau kode MK.
2. Informasi kode, nama, SKS, semester, dan jadwal.
3. Bagian `Tugas` berisi daftar tugas beserta deadline dan jumlah pengumpulan.
4. Tombol buat tugas.
5. Ketuk tugas membuka L4 Daftar Pengumpulan.
- Loading: skeleton seluruh bagian.
- Error: tombol `Coba lagi`.
- Empty tugas: `Belum ada tugas untuk mata kuliah ini.`

### L4 — Daftar Pengumpulan
Urutan komponen:
1. AppBar berjudul `Pengumpulan`.
2. Judul tugas, nama MK, dan deadline.
3. Daftar mahasiswa menampilkan nama, NIM, waktu kirim, status teks, dan nama file.
4. Ketuk pengumpulan untuk mengunduh atau membuka file melalui endpoint terautentikasi.
5. Tombol ubah tugas dan tombol hapus tugas.
- Sebelum hapus, tampilkan dialog konfirmasi.
- Jika tugas sudah memiliki pengumpulan, hapus ditolak dengan pesan backend.
- Loading: skeleton.
- Error: tombol `Coba lagi`.
- Empty: `Belum ada mahasiswa yang mengumpulkan.`

### L5 — Form Tugas dan Profile Dosen
Urutan komponen L5A Form:
1. Judul form `Buat Tugas` atau `Ubah Tugas`.
2. Field judul, deskripsi, dan deadline.
3. Deadline menggunakan date-time picker.
4. Tombol simpan dengan loading; konfirmasi hanya diwajibkan sebelum hapus.

Urutan komponen L5B Profile:
1. AppBar berjudul `Profile`.
2. Nama dan NIP.
3. Riwayat perubahan password dari `/me/password-histories`.
4. Tombol `Ganti Password`.
5. Bagian biometric placeholder menyatakan `Biometric` dan `Belum dikonfigurasi`.
6. Tombol `Keluar` dengan dialog konfirmasi.

- Loading/error/empty mengikuti aturan bersama.
- Bottom Navigation dosen tetap `Home`, `Courses`, `Profile`.

## Biometric (Phase 5)

### B1 — Toggle Biometric pada Profile
1. Bagian `Biometric` ditempatkan setelah tombol ganti password.
2. Jika Face tersedia, tampilkan Switch aktif/nonaktif.
3. Aktifkan: prompt face, lalu panggil enable dan simpan token secure storage.
4. Nonaktifkan: panggil disable, lalu hapus token secure storage.
5. Jika Face tidak tersedia, sembunyikan toggle dan tampilkan teks `Face Recognition tidak tersedia pada perangkat ini.`

### B2 — Login dengan Wajah
1. Tombol `Masuk dengan wajah` muncul bila token akun terakhir tersimpan dan Face tersedia.
2. Prompt biometric dijalankan sebelum panggil API.
3. Gagal/dibatalkan/ditolak backend: tampilkan pesan fallback dan pertahankan login password.
4. Logout tidak menghapus token biometric.

### B3 — Face Berbasis Kamera Lokal (Phase 5B)
1. Di Profil (mahasiswa dan dosen), setelah bagian `Biometric`: teks status `Wajah terdaftar` / `Wajah belum terdaftar` (dari `faceEnrolled`), teks bantu `Face kamera demo lokal, bukan Face Unlock bawaan Android.`, tombol `Daftarkan Wajah` (atau `Daftarkan Ulang Wajah` bila sudah terdaftar), dan bila terdaftar tombol merah `Hapus Data Wajah`. Hapus membuka ConfirmDialog judul `Hapus Data Wajah`, isi `Data wajah akan dihapus. Login dengan wajah tidak bisa digunakan sampai Anda mendaftar ulang.`, aksi `Hapus`; sukses menampilkan snackbar `Data wajah berhasil dihapus.` dan memuat ulang Profil. Tombol daftar hanya tampil jika `GET /auth/face/status` → `available: true`; selama memeriksa tampil `Memeriksa layanan wajah...`; bila offline tampil `Layanan wajah sedang offline. Pendaftaran wajah belum bisa dilakukan.` dan tombol `Periksa Lagi`. `Hapus Data Wajah` tetap tersedia saat offline.
2. Kamera depan menampilkan panduan wajah di tengah tanpa menyimpan foto aplikasi.
3. Enrolmen meminta lima sampel berurutan: lurus, menoleh sedikit kiri, menoleh sedikit kanan, mendongak sedikit, dan menunduk sedikit; arahan dan progres tampil di layar.
4. Foto sementara dihapus setelah dibaca; lima sampel dikirim bersama untuk melatih template lokal, bukan disimpan sebagai foto.
5. Setelah semua sampel diproses, backend mengirim status enrollemen ke profil.
6. Tombol `Masuk dengan wajah` pada login tersedia untuk akun yang sudah memiliki enrollment. Login dua langkah (liveness): `Langkah 1 dari 2` — `Lihat lurus ke kamera` (tombol `Ambil Foto Lurus`); setelah itu aplikasi meminta tantangan ke server lalu `Langkah 2 dari 2` — `Toleh sedikit ke KIRI Anda` / `Toleh sedikit ke KANAN Anda` (tombol `Ambil Foto Menoleh`). Teks bantu: `Cek keaslian: ikuti arahan dengan gerakan kecil dalam 60 detik.` Bila gagal (wajah tidak cocok, arah salah, waktu habis), tampilkan pesan merah, kembali ke langkah 1 dengan tantangan baru; password tetap tersedia.
7. Saat offline (`GET /auth/face/status` → `available: false` atau gagal jaringan), tombol kamera `Masuk dengan Wajah` di layar login disembunyikan dan login password tetap normal.
8. Pesan jelas menyatakan bahwa Face ini adalah MVP lokal, bukan Face Unlock bawaan Android.

## Gaya Visual — Design System v2 (2026-12-02)
Rujukan: `docs/DESIGN_SYSTEM.md` (token & komponen) dan `docs/UI_AUDIT.md` (perubahan per layar). Bagian ini **mengatur tata letak dan gaya**; teks fungsional, state (skeleton/error/empty), urutan komponen, dan alur pada bagian S/L/B/A tetap berlaku.

- **Umum:** latar `paper` hangat; halaman utama tanpa AppBar berwarna, judul halaman detail di AppBar (Crimson Pro 22). Item sejenis dalam satu `ListGroup` (radius 12, garis tipis, tanpa shadow), bukan satu kartu per item. Identitas akademik dengan `KeyValue`/`KeyValueRow` (label kecil + nilai, tanpa ikon; NIM/NIP/kode/IPK/jam memakai font mono). Status `StatusText`/`AssignmentStatus`: `Sudah dikumpulkan` ✓ hijau (ikon terisi), `Lewat deadline` merah, selain itu amber (ikon outline). Tarik-untuk-muat-ulang di daftar. Satu tombol utama (navy) per layar; aksi destruktif bergaris merah dan terpisah.
- **Login:** `LoginIllustration` (navy + aksen amber, tinggi 120, berhenti saat *reduce motion*) → `SISDIK` (wordmark Crimson Pro, warna tinta) + `Sistem Informasi Akademik` → `Masuk ke akun Anda` + `Gunakan NIM (mahasiswa) atau NIP (dosen).` → field NIM/NIP (mono, tanpa ikon depan) & Password (ikon mata) → `Lupa password?` rata kanan → error berikon → `Masuk` → pemisah `atau` → tombol wajah (bila tersedia; label boleh dua baris). Tidak overflow di 360×640 dengan teks 1.3×.
- **Splash:** wordmark `SISDIK` + tagline + garis progres tipis. **Sesi Berakhir:** empty state berikon timer di balik dialog. **Lupa Password:** judul `Reset password` (heading), deskripsi, field NIM/NIP mono, tombol; sukses = empty state `Permintaan tercatat`.
- **Ganti Password:** baris pemberitahuan navy muda berikon perisai (tanpa kartu), tiga field, `Aturan password` + lima aturan berikon (`check_circle` hijau / lingkaran abu-abu).
- **Data profil di Dashboard:** setiap Dashboard (mahasiswa/dosen) dibuka atau ditarik untuk refresh, aplikasi memuat ulang `GET /me` dan memperbarui data pengguna, sehingga IPK/prodi yang diubah admin tampil tanpa login ulang; Profil juga menyinkronkan data yang sama. Gagal memuat profil tidak menampilkan error (data terakhir tetap tampil).
- **Dashboard mahasiswa (S1):** `Selamat pagi/siang/sore/malam,` + nama (Crimson Pro 28), avatar 40 di kanan → satu baris NIM │ Program studi (`-` bila kosong) │ IPK → `Tugas terbaru` → satu grup `AssignmentRow`: kolom tanggal deadline (tanggal, bulan, jam; amber bila < 24 jam dan belum dikumpulkan), `kode · MK`, judul, status. Deskripsi tugas hanya di Detail Tugas.
- **Mata Kuliah (S2):** per semester `Semester N` + tahun akademik, satu grup berisi MK (nama utama, `kode · SKS` mono sekunder, chevron).
- **Detail MK (S3/L3):** kepala tanpa latar (kode mono, nama Crimson Pro 22, dosen/SKS/semester) → `Jadwal` (satu grup, `Senin · 08:00–09:40 · A101`) → `Tugas` (satu grup `AssignmentRow`; S3 menampilkan tanggal tanpa jam). Dosen: aksi `Buat Tugas` di kanan judul dan tombol utama di bawah; jumlah pengumpulan sebagai meta abu-abu.
- **Detail Tugas (S4):** kode·MK, judul, status, `Deadline` (mono), deskripsi sebagai teks baca → `Kumpulkan Tugas` (satu kartu: format & batas, file terpilih + ukuran, error, progres, `Pilih File`/`Ganti File`, `Kirim`) → `Riwayat Pengumpulan` (satu grup: nama file, ukuran · waktu, `Versi terbaru` hijau).
- **Profil (S5/L5):** foto 80 rata kiri (ketuk = ganti foto) + nama + peran + `Ganti foto` (bottom sheet `Ambil foto` / `Pilih dari galeri` / `Hapus foto` bila ada; hapus dengan konfirmasi) → NIM │ Program studi │ IPK (dosen/admin: NIP/ID Admin) → `Keamanan`: satu grup berisi Ganti Password, Biometric + switch, dan Face (status berikon, aksi sejajar teks) → `Riwayat Perubahan Password` (satu grup; label: Ganti password awal / Ganti password / Reset oleh admin; waktu mono) → `Keluar` bergaris merah.
- **Dashboard dosen (L1):** sapaan + nama + avatar → NIP │ `Mata kuliah diampu` → `Tugas yang Anda buat` (satu grup `AssignmentRow` + `N pengumpulan`).
- **Pengumpulan (L4):** kode·MK, judul, `Deadline`, tombol `Ubah` / `Hapus` (merah), `Mahasiswa mengumpulkan (N)`, satu grup per mahasiswa (avatar inisial 32 — foto tidak ditampilkan ke dosen, nama, `NIM … ·` waktu, nama file, `Versi terbaru` hijau, ikon unduh abu-abu).
- **Form Tugas:** field Judul/Deskripsi + petunjuk, `Deadline` sebagai field baca-saja bergaya input (ikon kalender di kanan, nilai mono), `Simpan`; mode ubah memuat dengan skeleton bentuk form.
- **Face kamera (B3):** `StepDots` + `Langkah X dari Y`, instruksi besar, petunjuk, preview kamera radius 16 dengan bingkai oval navy, error berikon, tombol berikon kamera.
- **Bottom Navigation:** `Home`, `Courses`, `Profile` (admin: `Home`, `Kelola`, `Profil`); tanpa indikator pil; tab aktif ikon terisi + label navy tebal, tidak aktif ikon outline abu-abu.

## Admin / Staf Akademik (2026-12-02)
Rujukan: `docs/superpowers/specs/2026-12-02-admin-role-design.md` (mockup disetujui). Gaya sama dengan bagian Redesign. Semua layar punya skeleton, error (`Coba lagi`), dan empty state.

- **Navigasi admin:** bottom navigation `Home` · `Kelola` · `Profil` (ikon `home_rounded`, `dashboard_rounded`, `person_rounded`). Rute `/admin/*` hanya untuk admin; admin tidak bisa membuka rute mahasiswa/dosen.
- **A1 Home:** avatar + sapaan + nama → angka besar 2 × 2 tanpa kartu/ikon `Mahasiswa`, `Dosen`, `Prodi`, `Mata kuliah` (akun aktif) → `Aksi cepat`: `Tambah mahasiswa`, `Tambah dosen`, `Permintaan reset password` (`N menunggu` amber berikon / `Tidak ada yang menunggu`), satu grup.
- **A2 Kelola:** satu grup baris `Mahasiswa` (`N aktif`), `Dosen` (`N aktif`), `Prodi` (`N prodi`), `Mata Kuliah` (`N MK`), jumlah di kanan + chevron.
- **A3 Daftar Mahasiswa/Dosen:** kolom cari (`Cari nama atau NIM/NIP`, jeda 300 ms), satu grup akun: nama + `NIM · kode prodi · IPK 3.50` (dosen: `NIP · N MK`); akun nonaktif tidak dipudarkan, ditandai `Nonaktif` merah berikon; tombol mengambang `Tambah`.
- **A4 Form Mahasiswa:** `Nama lengkap`, `NIM`, `Program studi` (dropdown), `IPK` (koma diterima, `IPK harus angka 0.00–4.00.`), catatan `Password awal = NIM…`, `Simpan`. Galat wajib: `Nama wajib diisi.`, `NIM wajib diisi.`, `Program studi wajib dipilih.`; pesan 409 server tampil merah di atas tombol. Sukses tambah: dialog `Akun dibuat. Password awal = NIM.` **Form Dosen:** `Nama lengkap`, `NIP`; `Akun dibuat. Password awal = NIP.`
- **A5 Detail Mahasiswa:** nama (Crimson Pro 22) + `NIM · prodi · IPK · Aktif/Nonaktif` → `Mata kuliah` + aksi `Atur semester` → satu grup semester `Semester N` + `tahun akademik · N MK · X SKS` (ketuk = atur semester itu) → `Akun`: grup `Edit data`, `Reset password` (konfirmasi; `Password direset ke NIM.`), lalu terpisah `Nonaktifkan akun` merah (konfirmasi) / `Aktifkan akun`. **Detail Dosen:** sama, dengan daftar `Mata kuliah diampu`.
- **A6 Atur Mata Kuliah:** chip semester `1`–`8`, dropdown `Tahun akademik` (Ganjil/Genap tahun berjalan ±1 + nilai tersimpan), daftar centang (nama, `kode · SKS`, tag `Umum` / `Prodi lain`, ikon gembok bila sudah ada pengumpulan sehingga tidak bisa dilepas), tombol `Simpan (N MK · X SKS)`. Semester yang belum diatur: semua MK prodi + Umum tercentang. Pesan 409 tampil di atas tombol.
- **A7 Prodi:** satu grup (kode mono abu-abu, nama, `N mahasiswa · N MK`, ikon hapus) + `Tambah`; form `Kode` + `Nama program studi`.
- **A8 Mata Kuliah:** filter chip `Semua`/`1`–`8` + dropdown prodi; satu grup `nama` + `kode · SKS · Semester · prodi/Umum`. Form: `Kode`, `Nama`, `SKS` (1–6), `Semester` (1–8), `Program studi` (`Umum (semua prodi)` pertama); bila terkunci: `Semester dan prodi terkunci karena MK sudah dipakai.` Detail: nama + meta, `Dosen pengampu` + `Tambah` (bottom sheet dosen aktif yang belum mengampu) + ikon lepas-orang merah (tooltip `Lepas dosen`, konfirmasi), `Edit mata kuliah`, `Hapus mata kuliah` merah (`Tidak bisa dihapus bila sudah ada tugas.`).
- **A9 Permintaan Reset Password:** satu grup: nama + `identifier · Mahasiswa/Dosen · waktu`; ketuk membuka detail akun; kosong: `Tidak ada permintaan reset password.`
- **Profil admin:** sama dengan Profil dosen, peran `Admin`, label `ID Admin`.

## Format dan Validasi Bersama (Phase 6)
Logika ada di `lib/core/formatters.dart` dan `lib/core/validators.dart` (diuji di `test/validators_formatters_test.dart`).
- Jadwal (S2/S3/L2/L3): `Senin · 08:00–09:40 · A101` — nama hari (1 = Senin … 7 = Minggu), jam tanpa detik, ruang atau `-`.
- Deadline: waktu lokal perangkat, format `8/12/2026 16:59` (Home dan Detail Tugas mahasiswa, Home/Detail MK/Pengumpulan/Form Tugas dosen); detail MK mahasiswa cukup tanggal `8/12/2026`. Waktu kirim pengumpulan dan riwayat ganti password memakai format yang sama.
- IPK: dua angka desimal; input admin menerima koma (`3,5` → 3.50).
- Ganti Password, daftar aturan (hijau bila terpenuhi): `Min 8 karakter`, `Huruf dan angka`, `Tidak boleh sama dengan password lama`, `Tidak boleh sama dengan NIM/NIP`, `Maksimal 72 karakter`. Simpan ditolak di aplikasi bila ada aturan yang belum terpenuhi; backend tetap memvalidasi ulang.
- Unduhan file dosen memakai nama asli dari `filename*` (UTF-8) dan dibersihkan dari komponen path sebelum disimpan di perangkat.

## Prioritas Dokumentasi

Jika ditemukan konflik:
1. PRD Addendum: keputusan kebutuhan dan business rules.
2. Security Design: mekanisme keamanan.
3. Database Design: struktur dan relasi database.
4. API Documentation: kontrak endpoint dan respons.
5. UI Screens: spesifikasi tampilan.
6. Phase Document: ruang lingkup implementasi fase.

Jika konflik menyangkut keputusan lintas dokumen,
jangan mengambil keputusan sendiri. Laporkan dan tanyakan.