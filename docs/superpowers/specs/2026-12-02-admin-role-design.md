# Role Admin / Staf Akademik

**Tanggal:** 2026-12-02 · **Status:** draf, menunggu persetujuan pengguna (builder check selesai, 2 pertanyaan dijawab)
**Rujukan:** `docs/requirements.md` (§ cakupan admin berubah), `docs/context.md`, `docs/database-design.md`, `docs/api-documentation.md`, `docs/ui-screens.md`, spesifikasi `2026-12-02-redesign-academic-blue-design.md` (gaya visual).

## 1. Intent

Sekarang semua data akademik (akun, prodi, IPK, mata kuliah, relasi MK) diisi **programmer** lewat script CLI dan database. Pengguna ingin peran itu diambil alih oleh **admin / staf akademik** langsung dari aplikasi Flutter yang sama di HP, supaya alur aplikasi lengkap tanpa programmer. Akun dibuat manual satu per satu oleh admin; disadari tidak ideal untuk ribuan mahasiswa, tetapi cukup untuk data yang ada sekarang.

Ini **perubahan cakupan**: `requirements.md` (baris 22, 178, 625–626) dan `context.md` §1 menyatakan dashboard admin di luar cakupan; dokumen itu ikut diperbarui.

## 2. Goals, Non-goals, Anti-goals

**Goals** — admin bisa, dari HP:
- Membuat, mengedit, menonaktifkan/mengaktifkan kembali akun **mahasiswa** (nama, NIM, prodi, IPK) dan **dosen** (nama, NIP); reset password.
- Membuat, mengedit, menghapus **program studi**.
- Membuat, mengedit, menghapus **mata kuliah** (kode, nama, SKS, semester, prodi atau Umum).
- Menentukan **dosen pengampu** tiap mata kuliah (boleh lebih dari satu).
- Menentukan **mata kuliah mahasiswa per semester** + tahun akademik (opsi B: daftar tersaring prodi, tercentang otomatis).
- Melihat dan menangani **permintaan reset password** (dari fitur Lupa Password).

**Non-goals**
- Aplikasi/web admin terpisah atau flavor build terpisah.
- Import massal dari aplikasi (CSV tetap lewat CLI `import-users`).
- Mengelola **jadwal kuliah** (`course_schedules`) — tetap lewat seed/database untuk sekarang.
- Admin membuat admin lain dari aplikasi.
- Penilaian/nilai mata kuliah; IPK tetap diisi manual oleh admin.

**Anti-goals** (gagal meski "jalan")
- Mahasiswa atau dosen bisa mengubah prodi, MK, atau IPK lewat API apa pun.
- Endpoint admin bisa diakses role lain, atau data admin bocor ke role lain.
- Hapus permanen yang menghilangkan riwayat tugas/pengumpulan.
- Regresi: test backend/Flutter yang ada gagal, atau fitur keamanan yang ada melemah.

## 3. Keputusan pengguna

| Topik | Keputusan |
|---|---|
| Tempat admin bekerja | Di aplikasi Flutter yang sama, lewat HP |
| Navigasi admin | **Opsi B**: 3 tab `Home · Kelola · Profil`; Kelola = 4 kotak (Mahasiswa, Dosen, Prodi, Mata Kuliah) |
| IPK | Diisi admin; mahasiswa tidak bisa mengubah prodi, MK, maupun IPK |
| Isi MK mahasiswa | **Opsi B**: per mahasiswa, pilih semester + tahun akademik, daftar = MK prodi mahasiswa di semester itu + MK Umum, tercentang otomatis |
| MK Umum | Satu MK punya satu prodi, atau kosong = Umum (muncul di semua prodi) |
| Prodi | Pindah ke tabel `study_programs` (CRUD), menggantikan CHECK migrasi 6 |
| Hapus akun | = nonaktifkan (`is_active = false`), bisa diaktifkan lagi |
| Hapus prodi | Ditolak bila masih dipakai mahasiswa atau MK |
| Hapus MK | Ditolak bila sudah punya tugas; selain itu relasi mahasiswa/dosen ikut terhapus |
| Lepas MK dari mahasiswa | Ditolak bila mahasiswa sudah mengumpulkan tugas di MK itu; MK yang sedang diambil selalu tampil di daftar (termasuk prodi lama) |
| Lepas dosen dari MK | Ditolak bila dosen itu punya tugas di MK tersebut |
| Password awal | **= NIM (mahasiswa) / NIP (dosen)**, wajib ganti saat login pertama |
| Admin pertama | Dibuat lewat CLI `create-user --role admin` |
| NIM/NIP | Boleh diedit admin (unik, tercatat audit) |
| Banyak dosen per MK | Boleh |
| Tampilan | Mockup 6 layar disetujui (§5.4) |

Risiko password awal = NIM disampaikan dan diterima pengguna: orang yang tahu NIM bisa login lebih dulu dari pemiliknya. Batasannya: `must_change_password` memaksa ganti saat login pertama dan `validatePasswordPolicy` sudah menolak password baru = NIM/NIP.

## 4. Approaches

- **A. Modul admin di backend yang sama + fitur admin di aplikasi Flutter yang sama (dipilih).** Mengikuti pola modul `students`/`lecturers` (`routes/controller/service/schema` + zod) dan `features/<role>` di Flutter; router mengarahkan berdasarkan role. Satu codebase, satu login, RBAC lewat `requireRole('admin')` yang sudah ada.
- B. Web admin terpisah — ditolak pengguna (folder baru, waktu).
- C. Flavor/build aplikasi admin terpisah — kerumitan build tanpa manfaat untuk demo.

Navigasi: opsi A (4 tab) vs **B (3 tab, dipilih)**. Isi MK: A (bebas) / **B (tersaring prodi, dipilih)** / C (paket otomatis, butuh "semester berjalan" mahasiswa).

## 5. Desain

### 5.1 Database — migrasi `7_admin_role.sql` (disetujui pengguna)

1. `ALTER TYPE user_role ADD VALUE IF NOT EXISTS 'admin';`
   *Catatan pelaksana:* nilai enum baru tidak boleh dipakai di transaksi yang sama dengan `ADD VALUE`; migrasi ini tidak memakai `'admin'` di baris lain. Down migration tidak bisa menghapus nilai enum di PostgreSQL — down cukup menghapus tabel/kolom lain dan didokumentasikan.
2. `admins (user_id UUID PK REFERENCES users(id) ON DELETE CASCADE, full_name VARCHAR(150) NOT NULL)`.
3. `study_programs (id UUID PK DEFAULT gen_random_uuid(), code VARCHAR(10) NOT NULL UNIQUE, name VARCHAR(100) NOT NULL UNIQUE, created_at, updated_at)`. Diisi 4 prodi: `MI` Manajemen Informatika, `TK` Teknik Komputer, `TRPL` Teknologi Rekayasa Perangkat Lunak, `TRMG` Teknologi Rekayasa Multimedia Grafis.
4. `students.study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT` (boleh NULL). Data lama dipindah: `UPDATE students s SET study_program_id = sp.id FROM study_programs sp WHERE sp.name = s.study_program`. Lalu `DROP CONSTRAINT students_study_program_check` dan `DROP COLUMN study_program`.
5. `courses.study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT` (NULL = MK Umum).
6. Down: kembalikan kolom teks `study_program` dari join; prodi di luar 4 prodi asli diisi NULL agar CHECK migrasi 6 bisa dipasang ulang; hapus kolom FK, `study_programs`, `admins`. *(Keputusan saya.)*

Tidak berubah: `student_courses` (PK `student_id, course_id` + `academic_term`), `lecturer_courses`, `users.is_active`.

### 5.2 Aturan bisnis

- **Buat akun:** password awal = identifier, di-hash Argon2id (util `hashPassword`), `must_change_password = true`. Mahasiswa: nama, NIM, prodi (wajib dipilih), IPK 0.00–4.00 (default 0). Dosen: nama, NIP. Identifier: tidak boleh bentrok (409 `IDENTIFIER_TAKEN`).
- **Edit akun:** nama, identifier, prodi, IPK (mahasiswa). Password tidak ikut berubah saat NIM diubah. Mengganti prodi mahasiswa tidak menghapus MK yang sudah diambil.
- **Nonaktifkan:** `is_active = false`; cabut semua `sessions` (`revoked_at`), `biometric_credentials`, `face_credentials` aktif. **Aktifkan:** `is_active = true` (kredensial biometric/face tetap tercabut, harus daftar ulang). Admin tidak bisa menonaktifkan dirinya sendiri dan tidak bisa mengelola akun admin lewat API.
- **Reset password:** password = identifier, `must_change_password = true`, cabut sesi/biometric/face, catat `password_histories (change_type = 'admin_reset')`, tandai semua `password_reset_requests` pending milik akun itu `done` + `handled_at`.
- **Prodi:** kode & nama unik. Hapus → 409 `STUDY_PROGRAM_IN_USE` bila dipakai `students` atau `courses`.
- **Mata kuliah:** kode unik, SKS 1–6, semester 1–8, prodi atau NULL. `semester` dan `study_program_id` **terkunci** (409 `COURSE_IN_USE`) bila MK sudah diambil mahasiswa atau punya tugas; kode, nama, SKS tetap bisa diedit. Form Flutter menonaktifkan dua field itu dengan keterangan. *(Keputusan saya: mencegah MK berpindah grup semester dan melanggar aturan prodi.)* Hapus → 409 `COURSE_HAS_ASSIGNMENTS` bila ada `assignments`; selain itu `DELETE` (relasi `student_courses`/`lecturer_courses` ter-cascade).
- **Dosen pengampu:** tambah/lepas baris `lecturer_courses`. Hanya dosen aktif yang bisa ditambahkan. **Melepas dosen ditolak** (409 `LECTURER_HAS_ASSIGNMENTS`) selama dosen itu punya tugas (`assignments.created_by`) di MK tersebut — query dosen yang ada mensyaratkan `lecturer_courses` + `created_by`, jadi melepasnya akan membuat tugas dan pengumpulan tak terlihat oleh siapa pun. *(Keputusan pengguna.)* Endpoint dosen yang ada tidak diubah.
- **MK mahasiswa per semester:** admin mengirim `{semester, academicTerm, courseIds[]}`. Server, dalam satu transaksi, mengganti isi semester itu: hapus baris `student_courses` mahasiswa yang MK-nya ber-`semester` = N, lalu sisipkan `courseIds` dengan `academicTerm`. Validasi: setiap MK ada, `courses.semester = N`, dan prodi MK = prodi mahasiswa **atau** NULL; selain itu 400. `academicTerm` format `YYYY/YYYY Ganjil|Genap` (tahun kedua = pertama + 1). Mahasiswa tanpa prodi → 400 (harus diisi dulu). **MK yang sudah diambil dan tetap dicentang lolos validasi prodi** (mis. MK prodi lama setelah prodi diganti). **Melepas MK ditolak** (409 `COURSE_HAS_SUBMISSIONS`, pesan menyebut kode MK) bila mahasiswa sudah punya pengumpulan pada tugas MK itu — query mahasiswa/dosen yang ada mensyaratkan `student_courses`, jadi melepasnya membuat pengumpulan tak terlihat. *(Keputusan pengguna.)* Daftar kandidat (layar 4) = MK prodi mahasiswa + Umum di semester N **+ MK yang sedang diambil di semester itu walau prodinya lain (bertanda "Prodi lain")**; yang sudah diambil tercentang, MK berpengumpulan diberi tanda terkunci; bila semester belum pernah diatur semua tercentang.
- **Mahasiswa/dosen tetap read-only** atas prodi, MK, IPK: tidak ada endpoint tulis untuk role mereka (sudah begitu; test integrity ditambah untuk endpoint admin).
- **Audit:** semua perubahan admin → `audit_logs` dengan `user_id` = admin, `entity_type`/`entity_id` = objek, `metadata` = field yang berubah (tanpa password/hash). Nama event: `ADMIN_USER_CREATED`, `ADMIN_USER_UPDATED`, `ADMIN_USER_DEACTIVATED`, `ADMIN_USER_ACTIVATED`, `ADMIN_PASSWORD_RESET`, `ADMIN_STUDY_PROGRAM_{CREATED,UPDATED,DELETED}`, `ADMIN_COURSE_{CREATED,UPDATED,DELETED}`, `ADMIN_LECTURER_ASSIGNED`, `ADMIN_LECTURER_UNASSIGNED`, `ADMIN_STUDENT_COURSES_SET`.

### 5.3 API — `/api/v1/admin/*`

Semua: `authenticate` + `requireRole('admin')` + `requirePasswordChanged`; body divalidasi zod; ID path UUID divalidasi (bukan UUID → 404). Respons mengikuti format `{data}` / error yang ada.

| Method | Path | Fungsi |
|---|---|---|
| GET | /admin/summary | Jumlah mahasiswa, dosen, prodi, MK, permintaan reset pending |
| GET | /admin/students?q= | Daftar (nama, NIM, prodi, IPK, aktif); `q` cari nama/NIM |
| POST | /admin/students | `{fullName, nim, studyProgramId, gpa?}` |
| GET | /admin/students/:id | Detail + MK per semester (semester, tahun akademik, jumlah MK, SKS, daftar MK) |
| PUT | /admin/students/:id | `{fullName?, nim?, studyProgramId?, gpa?}` |
| GET | /admin/students/:id/semesters/:semester/course-options | Kandidat MK (layar 4) + status tercentang + `academicTerm` tersimpan |
| PUT | /admin/students/:id/semesters/:semester/courses | `{academicTerm, courseIds[]}` (boleh kosong = kosongkan semester) |
| GET | /admin/lecturers?q= | Daftar (nama, NIP, aktif, jumlah MK) |
| POST | /admin/lecturers | `{fullName, nip}` |
| GET | /admin/lecturers/:id | Detail + MK yang diampu |
| PUT | /admin/lecturers/:id | `{fullName?, nip?}` |
| POST | /admin/users/:id/deactivate | Nonaktifkan mahasiswa/dosen |
| POST | /admin/users/:id/activate | Aktifkan kembali |
| POST | /admin/users/:id/reset-password | Password = NIM/NIP |
| GET | /admin/password-reset-requests | Pending (nama, identifier, role, waktu) |
| GET/POST | /admin/study-programs | Daftar (+ jumlah mahasiswa & MK) / buat `{code, name}` |
| PUT/DELETE | /admin/study-programs/:id | Ubah / hapus |
| GET/POST | /admin/courses?semester=&studyProgramId= | Daftar / buat `{code, name, credits, semester, studyProgramId \| null}` |
| GET/PUT/DELETE | /admin/courses/:id | Detail (+ dosen pengampu) / ubah / hapus |
| POST | /admin/courses/:id/lecturers | `{lecturerId}` |
| DELETE | /admin/courses/:id/lecturers/:lecturerId | Lepas dosen |

Endpoint `/users/:id/*` menolak target ber-role admin (404).
Endpoint lama: `GET /me` dan login mahasiswa tetap mengembalikan `studyProgram` sebagai **nama prodi** (string/null) via join — kontrak Flutter tidak berubah. Login/`/me` admin mengembalikan bentuk yang sama dengan dosen (`name`, `identifier`, `role: 'admin'`), mengikuti kontrak yang ada.

### 5.4 Flutter

- Router: role `admin` → `AdminShellScreen` (atau `MainShellScreen` bercabang per role, keputusan pelaksana) dengan `AppBottomNav` 3 tab berlabel `Home · Kelola · Profil` (ikon `home_rounded`, `tune_rounded`/`dashboard_rounded`, `person_rounded`). Rute admin hanya terjangkau role admin (redirect seperti rute role lain).
- `services/admin_service.dart` memakai Dio tunggal yang ada; layar di `features/admin/`; widget bersama dari `core/widgets/` dipakai ulang (AppCard, AppTextField, PrimaryButton, SecondaryButton, ConfirmDialog, AppBottomSheet, EmptyState, ErrorState, SkeletonBox, SectionHeader, InfoTile, ProfileAvatar).
- Layar (mockup disetujui, `.superpowers/brainstorm/.../admin-flows.html`):
  - **Home:** sapaan + avatar, 4 kartu jumlah, aksi cepat (Tambah mahasiswa, Tambah dosen), Permintaan reset password (jumlah pending → daftar; ketuk → detail akun).
  - **Kelola:** grid 4 kotak (Mahasiswa, Dosen, Prodi, Mata Kuliah) dengan jumlah.
  - **Daftar Mahasiswa/Dosen:** kolom cari, baris (nama, NIM/NIP · prodi · IPK), akun nonaktif pudar + "Nonaktif", tombol "+ Tambah".
  - **Form Mahasiswa/Dosen** (tambah & edit): mahasiswa = nama, NIM, prodi (dropdown dari API), IPK; dosen = nama, NIP. Setelah tambah: pesan "Akun dibuat. Password awal = NIM/NIP."
  - **Detail Mahasiswa:** kartu info; "Mata kuliah" per semester (semester · tahun akademik · jumlah MK · SKS) + "＋ Atur semester"; Edit, Reset password (ConfirmDialog), Nonaktifkan/Aktifkan (ConfirmDialog, merah).
  - **Detail Dosen:** kartu info, daftar MK diampu, Edit, Reset password, Nonaktifkan/Aktifkan.
  - **Atur Mata Kuliah:** chip semester 1–8, dropdown tahun akademik (Ganjil/Genap untuk tahun berjalan ±1 dan nilai tersimpan), checklist (nama, kode · SKS, tag "Umum"), tombol "Simpan (n MK · x SKS)".
  - **Daftar/Form Prodi:** kode + nama, jumlah mahasiswa/MK; hapus via ConfirmDialog, pesan error 409 ditampilkan.
  - **Daftar/Form/Detail Mata Kuliah:** filter semester & prodi; form kode, nama, SKS, semester, prodi ("Umum (semua prodi)"); detail menampilkan dosen pengampu (＋ Tambah lewat bottom sheet daftar dosen aktif, ✕ lepas), Edit, Hapus.
  - **Profil admin:** seperti profil dosen (nama, identifier, foto, ganti password, Face, Keluar).
- Semua layar punya state skeleton, error (Coba lagi), empty.

### 5.5 Script CLI & dokumen

- `create-user`: tambah `--role admin` (tabel `admins`); `--program` menerima **kode atau nama** prodi dan dicari di `study_programs`.
- `import-users`: kolom `program` dicari di `study_programs` (kode/nama).
- `set-program` dan `src/utils/studyProgram.js` (daftar tetap) **dihapus**; validasi pindah ke tabel.
- `seed`/`demo.sql`: tambah 1 akun admin demo, `study_program_id` untuk MK demo.
- Diperbarui: `requirements.md`, `context.md` (role & hak akses tabel §5), `database-design.md`, `api-documentation.md`, `security-design.md` (baris RBAC admin), `ui-screens.md`, `README.md` (langkah demo admin), `.github/copilot-instructions.md` bila menyebut "tanpa admin".

## 6. Constraints

- Aturan repo (`.github/copilot-instructions.md`): provider, go_router, Dio tunggal, widget bersama, komentar Bahasa Indonesia, query parameterized + zod, **migrasi baru (tidak mengedit migrasi lama)**, perintah DB dijalankan pengguna, **tidak ada git add/commit otomatis**.
- Light mode, gaya Academic Blue (spesifikasi redesign).
- Test lama tetap lulus. Test baru: RBAC (mahasiswa/dosen → `/admin/*` = 403; tanpa token = 401), CRUD tiap entitas, aturan hapus (409), lepas MK berpengumpulan (409), lepas dosen bertugas (409), MK prodi lama tetap tampil dan lolos simpan, kunci semester/prodi MK (409), nonaktifkan mencabut sesi (token lama → 401), reset password (login dengan NIM + wajib ganti), validasi MK per semester (semester salah/prodi lain → 400, MK Umum lolos), migrasi 7 memindahkan prodi lama dengan benar, audit tercatat; Flutter: router admin, form validasi, checklist.

## 7. Keputusan saya (bisa dikoreksi)

- Kode prodi (`MI`, `TK`, `TRPL`, `TRMG`) ditambahkan agar daftar ringkas di HP; nama tetap ditampilkan lengkap di profil mahasiswa.
- Prodi mahasiswa wajib saat dibuat dari aplikasi (data lama yang NULL tetap boleh).
- Reset password admin menandai permintaan Lupa Password terkait `done`.
- Mengaktifkan kembali akun tidak memulihkan biometric/face.
- Mengganti prodi mahasiswa tidak menghapus MK lama.

## 8. Diserahkan ke pelaksana

- Pembagian file/widget Flutter, nama rute, dan apakah shell admin terpisah atau bercabang.
- Paginasi daftar (data kecil; cukup `q` + batas 200 baris).
- Teks pesan error persis, urutan commit (diusulkan ke pengguna, bukan dijalankan).
