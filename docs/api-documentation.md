# SISDIK — Dokumentasi API

Base path: `/api/v1`. Format respons dan error: lihat `docs/context.md` bagian 6.
Kolom **Auth**: `-` publik, `JWT` butuh token, `S` mahasiswa, `L` dosen. Semua endpoint privat diblokir bila `must_change_password=true` (kecuali ditandai ★).

**Status:** perbarui kolom Status saat endpoint selesai (⬜ belum, ✅ selesai).

## Umum
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /health | - | Cek server dan koneksi DB → `{status: "ok", db: "up"}`; DB mati → `503 SERVICE_UNAVAILABLE` generik | ✅ |

## Auth dan Profil (Phase 2)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/login | - | Body `{identifier, password}` → `{token, expiresAt, user}` | ✅ |
| POST | /auth/logout ★ | JWT | Cabut sesi saat ini → `{data: null}` | ✅ |
| POST | /auth/change-password ★ | JWT | `{currentPassword, newPassword, confirmPassword}`, cabut semua sesi → `{data: null}` | ✅ |
| POST | /auth/forgot-password | - | `{identifier}`, selalu balasan generik → `{data: {}}` | ✅ |
| GET | /me ★ | JWT | Profil sendiri + `mustChangePassword`, `biometricEnabled` untuk perangkat dari query `deviceId`, dan `faceEnrolled` | ✅ |
| GET | /me/password-histories | JWT | Riwayat (tanggal, jenis) | ✅ |
| PUT | /me/photo | JWT | Unggah/ganti foto profil (multipart `photo`, JPEG/PNG ≤ 2 MB) → `{hasPhoto, photoUpdatedAt}` | ✅ |
| GET | /me/photo | JWT | Foto profil milik sendiri (`image/jpeg` 512×512, `Cache-Control: private, no-store`); 404 bila belum ada | ✅ |
| DELETE | /me/photo | JWT | Hapus foto profil (idempoten) → `{hasPhoto: false, photoUpdatedAt: null}` | ✅ |

### Kontrak Auth
- `expiresAt` berupa string ISO 8601 UTC, misalnya `2026-11-25T16:59:00Z`.
- `user` pada login dan `/me` menggunakan `role: "student" | "lecturer"` dan `identifier` sebagai NIM/NIP.
- Login pada mahasiswa mengembalikan profil: `{id, identifier, role, name, nim, gpa, studyProgram, mustChangePassword}`; `studyProgram` = nama prodi dari tabel `study_programs` atau `null`, diatur admin lewat `/admin/*` dan tidak dapat diubah mahasiswa. Login pada dosen mengembalikan: `{id, identifier, role, name, nip, mustChangePassword}`; pada admin: `{id, identifier, role: 'admin', name, mustChangePassword}`. (Koreksi 2026-12-02: kode memang mengirim `gpa` pada login mahasiswa; IPK hanya untuk ditampilkan dan tidak dapat diubah lewat endpoint mana pun.)
- `/me` mengembalikan profil berdasarkan role:
  - mahasiswa: `{id, identifier, role, name, nim, gpa, studyProgram, mustChangePassword, biometricEnabled, faceEnrolled}`;
  - dosen: `{id, identifier, role, name, nip, mustChangePassword, biometricEnabled, faceEnrolled}`.
- `faceEnrolled` bernilai `true` bila akun punya data wajah Face kamera aktif (tidak terikat perangkat).
- `/me` juga mengirim `hasPhoto` (boolean) dan `photoUpdatedAt` (ISO 8601 atau `null`). Foto diproses server dengan `sharp`: isi file dicek (magic bytes JPEG/PNG), maks 40 juta piksel, dipotong persegi 512×512, PNG transparan diberi latar putih, disimpan sebagai JPEG **tanpa metadata (EXIF/GPS)** di `uploads/profile-photos/` dengan nama acak. Tidak ada endpoint untuk melihat foto pengguna lain. Error: `400 VALIDATION_ERROR` (tanpa file), `400 FILE_TYPE_NOT_ALLOWED` (bukan JPEG/PNG valid), `413 FILE_TOO_LARGE` ("Ukuran foto maksimal 2 MB."). Audit `PROFILE_PHOTO_UPDATED`/`PROFILE_PHOTO_DELETED`.
- `gpa` pada mahasiswa memakai angka desimal dan ditampilkan UI dua angka di belakang koma. `biometricEnabled` bernilai boolean dan hanya dihitung untuk `deviceId` yang dikirim sebagai query, misalnya `GET /me?deviceId=<uuid>`.
- Semua sukses tetap menggunakan format `{ "data": ... }` pada `context.md`.
- `POST /auth/login` mengembalikan `INVALID_CREDENTIALS` untuk identifier atau password salah. Akun tidak aktif juga menggunakan `INVALID_CREDENTIALS` agar respons tidak membocorkan status akun.
- `POST /auth/change-password` menerima perubahan ketika `mustChangePassword=true` dan mencabut semua sesi. Password baru harus memenuhi kebijakan dari `prd-addendum.md`: min 8 karakter, mengandung huruf dan angka, tidak sama dengan password lama atau identifier, maks 72 karakter.
- `VALIDATION_ERROR` mengirim detail validasi per field. Field yang digunakan: `currentPassword`, `newPassword`, dan `confirmPassword`.
- `POST /auth/forgot-password` selalu sukses dengan respons generik untuk akun terdaftar maupun tidak terdaftar; UI tidak boleh menampilkan data dari respons backend.

## Mahasiswa (Phase 3)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /student/home/assignments | S | Tugas terbaru sesuai D-12 | ✅ |
| GET | /student/classes | S | Kelas yang diikuti (periode aktif dulu, lalu riwayat): `[{id, course{code,name,credits,semester}, classGroupName, period{id,label,isActive}, lecturers[{name,isCoordinator}], meetingUrl\|null, schedules}]` | ✅ |
| GET | /student/classes/:classId | S | Detail kelas + `assignments[{id,title,deadline,status,attachment\|null}]` | ✅ |
| GET | /student/assignments/:assignmentId | S | Detail tugas: `classId`, soal (`description`), `attachment{filename,sizeBytes}\|null`, status, `submission{answerText, file{filename,sizeBytes}\|null, submittedAt}\|null`, `grade{score, comment, gradedAt}\|null` | ✅ |
| GET | /student/assignments/:assignmentId/attachment | S | Unduh lampiran soal (SHA-256 dicek; audit `ASSIGNMENT_ATTACHMENT_DOWNLOADED`) | ✅ |
| POST | /student/assignments/:assignmentId/submissions | S | Pengumpulan **sekali** (`multipart/form-data`): `answerText` (≤ 20.000 karakter) dan/atau `file` (PDF/DOCX/PPTX/ZIP ≤ 10 MB), minimal salah satu → 201 `{answerText, file\|null, submittedAt}` | ✅ |
| GET | /student/assignments/:assignmentId/submissions | S | Riwayat pengumpulan sendiri (berversi hanya untuk data sebelum Fase 2A) | ✅ |

## Dosen (Phase 4)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /lecturer/home/assignments | L | Tugas buatannya + jumlah pengumpulan | ✅ |
| GET | /lecturer/classes | L | Kelas yang diampu: `[{id, course, classGroupName, period, isCoordinator, lecturers, memberCount, schedules}]` | ✅ |
| PUT | /lecturer/classes/:classId/meeting-url | L | `{meetingUrl: "https://…"\|null}` (≤ 500 karakter) → `{meetingUrl}`; audit `CLASS_MEETING_URL_UPDATED` | ✅ |
| GET | /lecturer/classes/:classId | L | Detail kelas (+ `meetingUrl`) + `assignments[{id,title,description,deadline,submissionCount,attachment\|null,createdBy}]` | ✅ |
| POST | /lecturer/classes/:classId/assignments | L | Buat tugas `{title, description (soal, ≤ 20.000 karakter), deadline}` | ✅ |
| PUT | /lecturer/assignments/:assignmentId/attachment | L | Unggah/ganti lampiran soal (multipart `file`; PDF/DOCX/PPTX ≤ 10 MB; satu file per tugas) → `{filename, sizeBytes}`; tipe salah → 400 `FILE_TYPE_NOT_ALLOWED`, terlalu besar → 413 `FILE_TOO_LARGE` | ✅ |
| DELETE | /lecturer/assignments/:assignmentId/attachment | L | Hapus lampiran | ✅ |
| GET | /lecturer/assignments/:assignmentId/attachment | L | Unduh lampiran | ✅ |
| GET | /lecturer/advisees | L | Rombel perwalian: `[{classGroup{id,name}, students[{id,name,nim,status,semester}]}]` | ✅ |
| PUT | /lecturer/assignments/:assignmentId | L | Ubah tugas | ✅ |
| DELETE | /lecturer/assignments/:assignmentId | L | Hapus (ditolak bila sudah ada pengumpulan) | ✅ |
| GET | /lecturer/assignments/:assignmentId/submissions | L | `{assignment, summary{memberCount, submittedCount, gradedCount}, students[{studentId, name, nim, removed, submission{id, submittedAt, hasAnswer, file\|null}\|null, grade{score, comment, gradedAt, gradedBy}\|null}]}`: anggota aktif + anggota dikeluarkan yang punya kiriman | ✅ |
| GET | /lecturer/assignments/:assignmentId/students/:studentId | L | Detail satu mahasiswa: `student`, `submission` (jawaban teks lengkap + file), `grade` | ✅ |
| PUT | /lecturer/assignments/:assignmentId/students/:studentId/grade | L | `{score: 0–100 (≤ 1 desimal), comment?: ≤ 2.000}` → upsert; tanpa kiriman hanya setelah deadline (`NOT_SUBMITTED_YET`); audit `GRADE_SAVED {studentId, from, to}` | ✅ |
| GET | /lecturer/submissions/:submissionId/file | L | Unduh file (cek dosen pengampu kelas) | ✅ |

Semua dosen pengampu sebuah kelas (tim teaching) boleh membuat, mengubah, dan menghapus tugas kelas itu serta melihat seluruh pengumpulannya. Kelas/tugas di luar kelas yang diampu → 404 + audit `ACCESS_DENIED`.

## Biometric (Phase 5)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/biometric/enable | JWT | `{deviceId}` → `{token, expiresAt}` (sekali tampil) | ✅ |
| DELETE | /auth/biometric | JWT | `{deviceId}`, nonaktifkan | ✅ |
| POST | /auth/biometric/login | - | `{identifier, deviceId, token}` → seperti login | ✅ |

### Biometric wajah berbasis kamera (Phase 5B)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/face/enroll | JWT | Upload tepat 5 sampel selfie JPEG/PNG (maks. 2 MB per foto, 10 MB total) dari pose berbeda; latih dan simpan template lokal | ✅ |
| GET | /auth/face/status | - | Status face service lokal → `{available: boolean}` (cek `/health` FastAPI, timeout 2 detik; selalu 200) | ✅ |
| POST | /auth/face/challenge | - | Tantangan liveness sekali pakai → `{challengeId, direction: left\|right, expiresInSeconds: 60}` | ✅ |
| POST | /auth/face/verify | - | Multipart `{identifier, challengeId, selfie (lurus), selfieTurn (menoleh sesuai direction)}` → login seperti password | ✅ |
| DELETE | /auth/face | JWT | Cabut enrollment wajah akun | ✅ |

- Enable/disable memakai session JWT aktif dan memeriksa `requirePasswordChanged`.
- Foto selfie untuk endpoint Face maksimal 2 MB per file.
- Token acak 32 byte dikembalikan sekali; database hanya menyimpan SHA-256 dan masa berlaku 30 hari.
- Login invalid memakai status `401 BIOMETRIC_INVALID` dan pesan fallback password.
- Face 5B hanya untuk demo lokal. Foto tidak disimpan permanen; server menyimpan vektor ciri SFace (bukan foto) untuk pencocokan. Template LBPH lama ditolak oleh face service dengan pesan agar pengguna mendaftar ulang wajah (`400 FACE_RECOGNITION_FAILED`).
- `GET /lecturer/submissions/:id/file` mengirim `Content-Disposition: attachment; filename="<ASCII>"; filename*=UTF-8''<nama asli>` (RFC 6266). Nama file upload multipart dibaca sebagai UTF-8.
- `POST /auth/change-password` juga mencabut data wajah aktif; pengguna harus mendaftar ulang wajah.
- Liveness: challenge disimpan di memori Express, hangus setelah 60 detik dan langsung dihapus saat dipakai (berhasil atau gagal). Error: `401 FACE_CHALLENGE_INVALID` (tidak dikenal/kedaluwarsa/sudah dipakai), `401 FACE_INVALID` (salah satu foto tidak cocok dengan template), `401 FACE_LIVENESS_FAILED` (arah toleh tidak sesuai). Klien meminta challenge baru untuk mencoba lagi.
- Jika layanan Face lokal offline, endpoint enroll/verify mengembalikan `503 FACE_SERVICE_UNAVAILABLE`; gunakan login password.

## Admin / Staf Akademik
Semua rute: JWT + role `admin` + sudah mengganti password awal (`requirePasswordChanged`). Mahasiswa/dosen → `403 FORBIDDEN`. ID path bukan UUID atau tidak dikenal → `404 NOT_FOUND`. Semua perubahan dicatat `audit_logs` (`ADMIN_*`, tanpa password/hash); edit akun mencatat hanya field yang berubah, dan perubahan NIM/NIP sebagai `{from, to}`.

| Method | Path | Fungsi |
|---|---|---|
| GET | /admin/summary | `{students, lecturers, studyPrograms, courses, pendingResetRequests}` (mahasiswa/dosen aktif) |
| GET | /admin/password-reset-requests | Permintaan Lupa Password `pending` (bukan admin), satu baris per akun (permintaan paling awal): `[{id, userId, name, identifier, role, requestedAt}]`; `pendingResetRequests` di summary menghitung akun |
| GET | /admin/students?q=&studyProgramId= | `[{id, name, nim, studyProgram: {id, code, name}\|null, gpa, isActive}]`; `q` cari nama/NIM, `studyProgramId` saring per prodi (admin prodi tetap terkunci ke prodinya) (maks 200 baris) |
| POST | /admin/students | `{fullName, nim, studyProgramId, gpa?}` → 201; password awal = NIM, wajib ganti |
| GET | /admin/students/:id | Detail + `mustChangePassword` + `classes: [{id, course, classGroupName, period}]` |
| PUT | /admin/students/:id | `{fullName?, nim?, studyProgramId?, gpa?}` (minimal satu) |
| GET | /admin/lecturers?q= | `[{id, name, nip, isActive, courseCount}]` |
| POST | /admin/lecturers | `{fullName, nip}` → 201; password awal = NIP |
| GET | /admin/lecturers/:id | Detail + `classes: [{id, course, classGroupName, period, isCoordinator}]` |
| PUT | /admin/lecturers/:id | `{fullName?, nip?}` |
| POST | /admin/users/:id/deactivate | Nonaktifkan; cabut sesi, biometric, data wajah → `{id, isActive: false}` |
| POST | /admin/users/:id/activate | Aktifkan kembali (biometric/wajah tidak dipulihkan) |
| POST | /admin/users/:id/reset-password | Password = NIM/NIP, wajib ganti, cabut sesi/biometric/wajah, riwayat `admin_reset`, permintaan reset → `done` |
| GET / POST | /admin/study-programs | `[{id, code, name, studentCount, courseCount}]` / `{code, name}` → 201 (kode di-uppercase) |
| PUT / DELETE | /admin/study-programs/:id | Ubah `{code, name}` / hapus |
| GET / POST | /admin/courses?semester=&studyProgramId= | `[{id, code, name, credits, semester, studyProgram\|null, lecturerCount, studentCount}]` / `{code, name, credits, semester, studyProgramId\|null}` → 201 (`null` = MK Umum) |
| GET / PUT / DELETE | /admin/courses/:id | Detail (+ `locked`, `classes`) / ubah / hapus (MK yang sudah punya kelas → 409 `COURSE_IN_USE`) |

Rute `/admin/users/:id/*` hanya untuk mahasiswa/dosen; akun admin → 404.

### Kelas (Fase 1B)
Kelas = MK × rombel × periode. Admin prodi membuka kelas untuk rombel di periode aktif; anggota awal = mahasiswa rombel (`source: rombel`). Mahasiswa yang ditambah/dipindah rombel otomatis disinkronkan ke kelas rombel barunya. Mahasiswa yang dikeluarkan tidak dihapus (`removed_at`), sehingga riwayat pengumpulannya tetap ada, tetapi ia tidak lagi melihat kelas dan tugasnya.

| Method | Path | Fungsi |
|---|---|---|
| GET | /admin/class-groups/:id/classes | `{period\|null, semester, classes: [{id, course, lecturers, memberCount, assignmentCount}], offerableCourses: [{id, code, name, credits, isGeneral}]}` (MK semester rombel yang belum dibuka) |
| POST | /admin/class-groups/:id/classes | `{courses: [{courseId, lecturerIds: uuid[], coordinatorId}]}` → 201 `{created}`; tanpa periode aktif → 409 `NO_ACTIVE_PERIOD` |
| GET | /admin/classes/:id | Detail: `course`, `classGroup`, `period`, `lecturers[…isCoordinator]`, `members[{id,nim,name,source,removedAt}]`, `assignmentCount` |
| PUT | /admin/classes/:id/lecturers | `{lecturerIds, coordinatorId}` (koordinator wajib salah satu dosen) |
| POST | /admin/classes/:id/members | `{studentId}` → tambah manual / pulihkan anggota yang dikeluarkan |
| DELETE | /admin/classes/:id/members/:studentId | Keluarkan anggota (soft) |
| DELETE | /admin/classes/:id | Hapus kelas (ditolak bila sudah ada tugas) |

Kode error kelas: 409 `CLASS_EXISTS`, `CLASS_HAS_ASSIGNMENTS`, `MEMBER_EXISTS`, `NO_ACTIVE_PERIOD`; 400 `COORDINATOR_REQUIRED`, `LECTURER_INACTIVE`, `INVALID_COURSE_SELECTION` (MK bukan semester/prodi rombel), `STUDENT_OTHER_PROGRAM`. Audit: `ADMIN_CLASS_CREATED`, `ADMIN_CLASS_DELETED`, `ADMIN_CLASS_LECTURERS_UPDATED`, `ADMIN_CLASS_MEMBER_ADDED`, `ADMIN_CLASS_MEMBER_REMOVED`.

### Presensi (Fase 2B)
Dosen membuka sesi presensi; kode 6 digit tetap selama sesi dan hanya terlihat oleh dosen pengampu (disimpan polos selama sesi terbuka untuk ditampilkan, dihapus saat tutup; dicek lewat hash SHA-256 `sessionId:kode`). Satu sesi terbuka per kelas, durasi 5–60 menit (bawaan 15). Sesi lewat `closesAt` ditutup otomatis saat diakses. Anggota tanpa catatan pada sesi tertutup = `alpa`. Persen = hadir ÷ sesi tertutup.

| Method | Path | Fungsi |
|---|---|---|
| POST | /lecturer/classes/:classId/attendance-sessions | `{meetingNumber?, durationMinutes?, requireFace?}` → 201 sesi + `code`; 400 `PERIOD_NOT_ACTIVE`, 409 `SESSION_ALREADY_OPEN` / `MEETING_EXISTS` |
| GET | /lecturer/classes/:classId/attendance-sessions | `{openSession{…code}\|null, sessions[{id, meetingNumber, isOpen, counts{hadir,izin,sakit,alpa,belum}}]}` |
| GET | /lecturer/classes/:classId/attendance-recap | `{sessions[…], students[{studentId, name, nim, hadir, izin, sakit, alpa, percent}]}` (sesi tertutup saja) |
| GET | /lecturer/attendance-sessions/:sessionId | Sesi + `code` (hanya saat terbuka) + `students[{studentId, name, nim, status, method, recordedAt}]` |
| POST | /lecturer/attendance-sessions/:sessionId/close | Tutup sekarang |
| DELETE | /lecturer/attendance-sessions/:sessionId | Hapus sesi tanpa catatan (409 `SESSION_HAS_RECORDS`) |
| PUT | /lecturer/attendance-sessions/:sessionId/students/:studentId | `{status: hadir\|izin\|sakit\|alpa}` → catatan `method: manual` |
| GET | /student/classes/:classId/attendance | `{openSession{id, meetingNumber, requireFace, closesAt, recorded}\|null, history[{meetingNumber, openedAt, status}], summary{hadir, izin, sakit, alpa, percent}}` — tanpa kode |
| POST | /student/attendance-sessions/:sessionId/check-in | JSON `{code}`; sesi wajib wajah: multipart `code`, `challengeId` (dari `/auth/face/challenge`), `selfie`, `selfieTurn` (JPEG/PNG ≤ 2 MB) → 201 `{status: hadir, method: code\|code_face, recordedAt}` |

Urutan cek check-in: sesi terbuka (400 `SESSION_CLOSED`) → belum tercatat (409 `ALREADY_RECORDED`) → batas 5 kode salah per sesi (429 `TOO_MANY_ATTEMPTS`) → kode (400 `INVALID_CODE`, percobaan +1) → wajah bila wajib (400 `FACE_REQUIRED` / `FACE_NOT_ENROLLED`, 401 `FACE_INVALID` / `FACE_LIVENESS_FAILED`, 503 `FACE_SERVICE_UNAVAILABLE`). Gagal wajah tidak menambah percobaan kode. Embedding wajah diambil dari akun yang login. Bukan anggota / dikeluarkan → 404. Audit: `ATTENDANCE_SESSION_OPENED/CLOSED/DELETED`, `ATTENDANCE_STATUS_CHANGED {studentId, from, to}`, `ATTENDANCE_RECORDED {method}`, `ATTENDANCE_CODE_FAILED {attempts}` (kode tidak pernah masuk audit).

### Nilai akhir, pengesahan, transkrip (Fase 3)
Skala: A ≥ 81 (4), B ≥ 71 (3), C ≥ 61 (2), D ≥ 41 (1), E (0). Nilai berstatus mengikuti batch (`draft → submitted → approved`, atau `returned` lalu diajukan ulang). IPS/IPK = Σ(bobot × SKS) ÷ ΣSKS, dibulatkan 2 desimal, **hanya dari batch `approved`**; MK diulang memakai nilai periode terbaru untuk IPK. `students.gpa` dihapus; login, `GET /me`, dan daftar akun admin menyertakan `gpa` dan `totalCredits` hasil hitung (`null` bila belum ada nilai).

| Method | Path | Fungsi |
|---|---|---|
| GET | /student/transcript | `{gpa, totalCredits, semesters[{period{id,label}, ips, credits, courses[{code, name, credits, score, letter, points, repeated}]}]}` |
| GET | /lecturer/classes/:classId/final-grades | Daftar anggota + rekap tugas/presensi + `score/letter`, status batch, `isCoordinator` |
| PUT | /lecturer/classes/:classId/final-grades/:studentId | `{score}` 0–100 (1 desimal) → simpan draft; 409 `BATCH_LOCKED` bila sudah diajukan/disahkan |
| POST | /lecturer/classes/:classId/final-grades/submit | Koordinator saja (403 `COORDINATOR_ONLY`); semua anggota wajib bernilai (400 `GRADES_INCOMPLETE`) |
| POST | /lecturer/classes/:classId/final-grades/:studentId/revisions | `{score, reason}` untuk nilai yang sudah disahkan (409 `GRADE_NOT_APPROVED` / `REVISION_PENDING`) |
| GET | /lecturer/grade-approvals | Kaprodi aktif (403 `NOT_KAPRODI`): batch `submitted` dan revisi `pending` prodinya |
| GET | /lecturer/grade-approvals/batches/:batchId | Detail batch + daftar nilai |
| POST | /lecturer/grade-approvals/batches/:batchId/approve \| return | `return` wajib `{note}` (400 `NOTE_REQUIRED`); 409 `BATCH_NOT_SUBMITTED` |
| POST | /lecturer/grade-approvals/revisions/:revisionId/approve \| reject | 409 `REVISION_DECIDED` bila sudah diputuskan |
| POST | /admin/grade-imports | Multipart `file` (CSV) + `dryRun` (`true` = pratinjau). Header `nim,kode_mk,tahun_akademik,periode,nilai_angka,nilai_huruf`; semua-atau-tidak, 400 `IMPORT_INVALID` dengan `errors[{line, field, message}]`; hasil satu batch `submitted` per periode menunggu Kaprodi |
| GET | /admin/grade-imports | Riwayat import (sesuai cakupan admin) |
| DELETE | /admin/grade-imports/:id | Hapus import yang belum disahkan (409 `BATCH_APPROVED`) |

Audit: `FINAL_GRADE_SAVED {from, to}`, `GRADE_BATCH_SUBMITTED/APPROVED/RETURNED`, `GRADE_REVISION_REQUESTED/REJECTED`, `GRADE_REVISED {from, to}`, `GRADE_IMPORT_CREATED/DELETED`. Contoh CSV: `docs/contoh-import-nilai.csv`.

### Jadwal, pengumuman, kalender, Beranda (Fase 4A)
Jadwal menempel ke **kelas** (MK × rombel × periode), Senin–Sabtu 06:00–22:00, rentang `[mulai, selesai)` (selesai = mulai kelas lain bukan bentrok). Ruang dinormalkan huruf besar. "Hari ini" = zona `Asia/Jakarta`.

| Method | Path | Fungsi |
|---|---|---|
| GET | /admin/classes/:id/schedules | Slot kelas `[{id, dayOfWeek, startTime, endTime, room}]` (cakupan admin; prodi lain 404 + `ACCESS_DENIED`) |
| POST | /admin/classes/:id/schedules | `{dayOfWeek 1–6, startTime, endTime, room}` → 201 daftar slot; 409 `ROOM_CONFLICT` / `LECTURER_CONFLICT` / `CLASS_GROUP_CONFLICT` (`details[0]{classLabel, dayOfWeek, startTime, endTime}`), 400 `PERIOD_CLOSED` |
| PUT/DELETE | /admin/classes/:id/schedules/:scheduleId | Ubah (slot sendiri tidak dihitung bentrok) / hapus → daftar slot |
| GET | /lecturer/schedule | Jadwal mingguan `[{dayOfWeek 1–6, items[{classId, courseCode, courseName, classLabel, startTime, endTime, room}]}]` |
| GET | /announcements?page= | Pengumuman untuk saya (belum kedaluwarsa), `pinned` dulu lalu terbaru, 20 per halaman: `{items[{id, title, body, scope, audience, targetLabel, authorId, authorName, pinned, createdAt, expiresAt}], page, hasMore}` |
| GET | /announcements/mine | Buatan sendiri, termasuk kedaluwarsa (admin & dosen) |
| POST | /announcements | `{scope department\|study_program\|class, audience?, studyProgramId?, cohortYear?, classGroupId?, classId?, title ≤ 150, body ≤ 5000, pinned?, expiresAt?}`; admin jurusan → `department`, admin prodi → `study_program` prodinya, dosen → `class` ampuannya; lainnya 403/404 |
| PUT/DELETE | /announcements/:id | Ubah judul/isi/pin/kedaluwarsa/audience (pembuat saja); hapus: pembuat, admin jurusan, admin prodi (prodinya) |
| GET | /classes/:classId/announcements | Pengumuman kelas untuk anggota aktif / dosen pengampu (lainnya 404) |
| GET | /academic-events?periodId= | Agenda periode (default aktif) `[{id, periodId, title, kind kuliah\|uts\|uas\|libur\|lainnya, startsOn, endsOn, description}]` |
| POST/PUT/DELETE | /admin/academic-events[/:id] | Admin jurusan saja (admin prodi 403); `ends_on >= starts_on` |
| GET | /home | `{today, todaySchedule[], announcements[≤5], events[≤4]}`; admin: tanpa jadwal, pengumuman = buatan sendiri |

Penerima pengumuman dihitung saat dibaca: mahasiswa ← jurusan (all/students), prodinya sesuai saringan angkatan/rombel, kelas yang ia ikuti (`removed_at IS NULL`); dosen ← jurusan (all/lecturers), prodi dari kelas yang ia ampu periode aktif, kelas ampuan. Audit: `CLASS_SCHEDULE_*`, `ANNOUNCEMENT_* {scope, targetId}` (tanpa isi), `ACADEMIC_EVENT_*`.

### Profil, aktivitas akun, peringatan keamanan (Fase 4B)
Field profil: `gender L|P|null`, `bio ≤ 300`, `email ≤ 120` (huruf kecil), `phone` no. WA disimpan `62…` (input `08…`/`+62…`/`62…`, spasi/strip/titik dibuang, 10–15 digit); dosen juga `academicTitlePrefix ≤ 30`, `academicTitleSuffix ≤ 60`. String kosong = hapus (null).

| Method | Path | Fungsi |
|---|---|---|
| GET | /me | Ditambah `gender, bio, email, phone` (+ gelar untuk dosen) |
| PATCH | /me/profile | `{bio?, email?, phone?}` saja (field lain 400, minimal satu) → `{bio, email, phone}`; audit `PROFILE_UPDATED {fields}` tanpa nilai |
| GET | /users/:id/profile | `{id, role, fullName, gender, bio, hasPhoto, identifier?, academicTitlePrefix?, academicTitleSuffix?, studyProgram?}` + `email, phone` **hanya bila berhak** (properti tidak dikirim, bukan 403). Akun nonaktif / tidak ada / id bukan UUID → 404 |
| GET | /me/activity?cursor=&limit= | `{items[{id (string), action, label, createdAt, ipAddress, summary}], nextCursor}`; 90 hari, terbaru dulu, `limit` 1–50 (default 20) |
| PUT | /admin/students/:id | Ditambah `gender, email, phone` |
| PUT | /admin/lecturers/:id | Ditambah `gender, email, phone, academicTitlePrefix, academicTitleSuffix` (admin jurusan) |
| GET | /admin/security-alerts?days= | `{items[{type, label, user{id, identifier, fullName, role, studyProgram}\|null, ipAddress, count, firstAt, lastAt}]}`, `days` 1–30 (default 7), terbaru dulu |

**Kontak (`canSeeContact`)**: pemilik; admin jurusan (semua) / admin prodi (mahasiswa prodinya); dosen ↔ mahasiswa bila dosen mengampu kelas **periode aktif** yang diikuti mahasiswa itu atau menjadi wali rombelnya. Dosen ↔ dosen dan mahasiswa ↔ mahasiswa: tidak.

**Aktivitas (allowlist)**: `LOGIN_SUCCESS, LOGIN_FAILED, LOGOUT, PASSWORD_CHANGED, PROFILE_UPDATED`, awalan `FACE_, BIOMETRIC_, PROFILE_PHOTO_, SUBMISSION_, ATTENDANCE_, GRADE_`. Metadata mentah tidak pernah dikirim; `summary` hanya dari jenis entitas. `LOGIN_FAILED` tanpa akun yang jelas tidak masuk aktivitas siapa pun.

**Jenis peringatan** (dihitung saat dibaca dari `audit_logs`):
- `LOGIN_BURST_ACCOUNT`: ≥ 5 `LOGIN_FAILED` untuk satu akun dalam jendela 15 menit.
- `LOGIN_BURST_IP`: ≥ 5 dari satu IP dalam 15 menit, lintas akun termasuk NIM/NIP tak terdaftar; **hanya admin jurusan**.
- `INACTIVE_LOGIN`: login ke akun nonaktif (`LOGIN_FAILED` dengan `metadata.reason = 'inactive'`).
- `ATTENDANCE_LOCKOUT`: `ATTENDANCE_CODE_FAILED` yang mencapai 5 percobaan.

Admin prodi hanya melihat mahasiswa prodinya. Login gagal kini mencatat `metadata {identifier, reason: password|inactive|unknown}`; respons ke klien tetap `INVALID_CREDENTIALS`.

### Cakupan admin (Fase 1A)
Satu role `admin` dengan cakupan `admins.scope`: **`department`** (admin jurusan, mis. `ADMKI`) atau **`study_program`** (admin prodi, mis. `ADMTRPL`). Login dan `GET /me` admin menyertakan `adminScope: {scope, department, studyProgram}`.
- Admin prodi hanya melihat/mengubah mahasiswa, rombel, MK (MK prodinya + MK Umum hanya-baca), dan dosen pengampu di prodinya. Data prodi lain → `404 NOT_FOUND` + audit `ACCESS_DENIED`.
- Rute bertanda **J** khusus admin jurusan; admin prodi → `403 FORBIDDEN`. Juga khusus jurusan: tambah/ubah dosen, CRUD prodi, ubah/hapus MK Umum.
- `gpa` tidak lagi diterima di `POST/PUT /admin/students` (IPK akan dihitung dari nilai resmi, Fase 3). `POST /admin/students` kini wajib `cohortYear`, opsional `classGroupId`; `PUT` menerima juga `status` (`aktif|cuti|lulus|keluar`) dan `semesterAdjustment` (−8…8). Daftar/detail mahasiswa menampilkan `cohortYear`, `classGroup`, `status`, `semester` (dihitung).
- Semester = `(tahun awal periode aktif − angkatan) × 2 + (ganjil ? 1 : 2) + semesterAdjustment`.

| Method | Path | Fungsi |
|---|---|---|
| GET | /admin/academic-periods | Daftar periode `[{id, startYear, term, label, startsOn, endsOn, isActive}]` |
| POST / PUT / DELETE | /admin/academic-periods[/:id] **J** | `{startYear, term: ganjil\|genap, startsOn, endsOn}`; hapus periode aktif → 409 `PERIOD_ACTIVE_LOCKED` |
| POST | /admin/academic-periods/:id/activate **J** | Jadikan satu-satunya periode aktif |
| GET | /admin/class-groups?studyProgramId=&cohortYear= | Rombel + `semester`, `advisor`, `studentCount`; nama mis. `TRPL 3A` |
| POST / PUT / DELETE | /admin/class-groups[/:id] | `{studyProgramId, cohortYear, section: A–ZZZ, advisorLecturerId?}`; hapus yang punya mahasiswa → 409 `CLASS_GROUP_IN_USE` |
| GET | /admin/class-groups/:id | Detail + daftar mahasiswa |
| POST | /admin/class-groups/:id/status | `{status}` → ubah status seluruh mahasiswa rombel (mis. lulus) |
| GET / POST | /admin/admins **J** | Akun admin prodi / `{identifier, fullName, studyProgramId}` → 201, password awal = ID |
| PUT | /admin/admins/:id **J** | `{fullName?, studyProgramId?}` |
| POST | /admin/admins/:id/{deactivate,activate,reset-password} **J** | Sama seperti `/admin/users/:id/*`, untuk admin prodi |
| GET | /admin/positions?active=true | Jabatan dosen `[{id, position, lecturer, department\|studyProgram, startsOn, endsOn}]` |
| POST | /admin/positions **J** | `{lecturerId, position: kajur\|sekjur\|kaprodi\|kalab, studyProgramId?}` (wajib untuk kaprodi/kalab) |
| POST | /admin/positions/:id/end **J** | `{endsOn?}` mengakhiri jabatan |
| POST | /admin/students/import | multipart `file` (CSV ≤ 1 MB, ≤ 1000 baris, header `nim,nama,angkatan,rombel,email`), `dryRun=true\|false`, `studyProgramId` (wajib admin jurusan). Semua-atau-tidak: satu baris salah → 400 `IMPORT_INVALID` dengan `details: [{line, field, message}]`. Sukses → `{total, created, classGroupsCreated}`; rombel yang belum ada dibuat otomatis |

Kode error tambahan: 409 `PERIOD_EXISTS`, `PERIOD_ACTIVE_LOCKED`, `CLASS_GROUP_EXISTS`, `CLASS_GROUP_IN_USE`, `POSITION_OCCUPIED` (jabatan masih terisi), `POSITION_ENDED`; 400 `IMPORT_INVALID`.

Kode error admin:
| Status | Kode | Kapan |
|---|---|---|
| 409 | `IDENTIFIER_TAKEN` | NIM/NIP sudah dipakai akun lain |
| 409 | `STUDY_PROGRAM_TAKEN` / `COURSE_CODE_TAKEN` | Kode/nama prodi atau kode MK sudah dipakai |
| 409 | `STUDY_PROGRAM_IN_USE` | Hapus prodi yang masih dipakai mahasiswa/MK |
| 409 | `COURSE_IN_USE` | Ubah semester/prodi, atau hapus, MK yang sudah punya kelas |
| 400 | `LECTURER_INACTIVE` | Menambahkan dosen nonaktif ke kelas |

## Contoh Request/Response
Contoh memakai `curl` ke `http://localhost:3000/api/v1`. UUID, token, dan waktu hanya ilustrasi. Semua sukses berbentuk `{"data": ...}`, semua gagal berbentuk `{"error": {"code", "message", "details"}}`.

### Health
```http
GET /api/v1/health
```
```json
200 {"data": {"status": "ok", "db": "up"}}
503 {"error": {"code": "SERVICE_UNAVAILABLE", "message": "Layanan database tidak tersedia.", "details": []}}
```

### Login berhasil dan gagal
```bash
curl -X POST http://localhost:3000/api/v1/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"identifier": "2301001", "password": "<password>"}'
```
```json
200 {"data": {
  "token": "eyJhbGciOiJIUzI1NiIs...",
  "expiresAt": "2026-12-02T09:30:00.000Z",
  "user": {"id": "1111…", "identifier": "2301001", "role": "student", "name": "Budi Mahasiswa", "nim": "2301001", "gpa": 3.5, "mustChangePassword": false}
}}
401 {"error": {"code": "INVALID_CREDENTIALS", "message": "NIM/NIP atau password salah.", "details": []}}
```
Respons 401 identik untuk password salah dan akun yang tidak ada.

### Request privat dan token tidak valid
```bash
curl http://localhost:3000/api/v1/me -H 'Authorization: Bearer <token>'
```
```json
200 {"data": {"id": "1111…", "identifier": "2301001", "role": "student", "name": "Budi Mahasiswa", "nim": "2301001", "gpa": 3.5, "mustChangePassword": false, "biometricEnabled": false, "faceEnrolled": true}}
401 {"error": {"code": "TOKEN_EXPIRED", "message": "Sesi telah berakhir.", "details": []}}
401 {"error": {"code": "TOKEN_REVOKED", "message": "Sesi telah dicabut atau berakhir.", "details": []}}
403 {"error": {"code": "PASSWORD_CHANGE_REQUIRED", "message": "Anda wajib mengganti password terlebih dahulu.", "details": []}}
```

### Ganti password dengan kebijakan tidak terpenuhi
```bash
curl -X POST http://localhost:3000/api/v1/auth/change-password -H 'Authorization: Bearer <token>' \
  -H 'Content-Type: application/json' \
  -d '{"currentPassword": "<lama>", "newPassword": "pendek", "confirmPassword": "pendek"}'
```
```json
400 {"error": {"code": "VALIDATION_ERROR", "message": "Password baru tidak memenuhi kebijakan.", "details": [
  {"field": "newPassword", "message": "Password minimal 8 karakter."},
  {"field": "newPassword", "message": "Password harus mengandung huruf dan angka."}
]}}
```

### Upload pengumpulan (mahasiswa)
```bash
curl -X POST http://localhost:3000/api/v1/student/assignments/<assignmentId>/submissions \
  -H 'Authorization: Bearer <token-mahasiswa>' -F 'answerText=Jawaban essay saya…' -F 'file=@laporan.pdf;type=application/pdf'
```
```json
201 {"data": {"answerText": "Jawaban essay saya…", "file": {"filename": "laporan.pdf", "sizeBytes": 18234}, "submittedAt": "2026-12-14T08:15:00.000Z"}}
400 {"error": {"code": "SUBMISSION_EMPTY", "message": "Isi jawaban atau pilih file terlebih dahulu.", "details": []}}
409 {"error": {"code": "ALREADY_SUBMITTED", "message": "Tugas ini sudah dikumpulkan dan tidak dapat dikirim ulang.", "details": []}}
400 {"error": {"code": "FILE_TYPE_NOT_ALLOWED", "message": "File harus berupa PDF, DOCX, PPTX, atau ZIP yang valid.", "details": []}}
400 {"error": {"code": "DEADLINE_PASSED", "message": "Pengumpulan ditolak karena deadline telah lewat.", "details": []}}
413 {"error": {"code": "FILE_TOO_LARGE", "message": "Ukuran file maksimal 10 MB.", "details": []}}
404 {"error": {"code": "NOT_FOUND", "message": "Tugas tidak ditemukan.", "details": []}}
```
404 juga dipakai untuk tugas dari kelas yang tidak diikuti, agar keberadaan data lain tidak bocor.

### Buat, hapus tugas, dan unduh file (dosen)
```bash
curl -X POST http://localhost:3000/api/v1/lecturer/classes/<classId>/assignments -H 'Authorization: Bearer <token-dosen>' \
  -H 'Content-Type: application/json' \
  -d '{"title": "Tugas 2", "description": "Implementasi API", "deadline": "2026-12-15T16:59:00.000Z"}'
```
```json
201 {"data": {"id": "2222…", "title": "Tugas 2", "description": "Implementasi API", "deadline": "2026-12-15T16:59:00.000Z"}}
400 {"error": {"code": "INVALID_DEADLINE", "message": "Deadline harus di masa depan.", "details": []}}
```
```bash
curl -X PUT http://localhost:3000/api/v1/lecturer/assignments/<assignmentId>/attachment -H 'Authorization: Bearer <token-dosen>' \
  -F 'file=@soal-essay.pptx'
```
```json
200 {"data": {"filename": "soal-essay.pptx", "sizeBytes": 48211}}
400 {"error": {"code": "FILE_TYPE_NOT_ALLOWED", "message": "File harus berupa PDF, DOCX, atau PPTX yang valid.", "details": []}}
```
```http
DELETE /api/v1/lecturer/assignments/<assignmentId>
409 {"error": {"code": "ASSIGNMENT_HAS_SUBMISSIONS", "message": "Tugas sudah memiliki pengumpulan dan tidak dapat dihapus.", "details": []}}
```
```http
GET /api/v1/lecturer/submissions/<submissionId>/file
200 Content-Type: application/pdf
    Content-Disposition: attachment; filename="Laporan_final.pdf"; filename*=UTF-8''Laporan%E2%80%94final.pdf
    <isi file biner, SHA-256 dicek terhadap nilai saat upload>
```

### Login wajah dengan liveness (Face kamera lokal)
```bash
curl http://localhost:3000/api/v1/auth/face/status
# 200 {"data": {"available": true}}

curl -X POST http://localhost:3000/api/v1/auth/face/challenge
# 201 {"data": {"challengeId": "3333…", "direction": "left", "expiresInSeconds": 60}}

curl -X POST http://localhost:3000/api/v1/auth/face/verify \
  -F identifier=2301001 -F challengeId=3333… \
  -F 'selfie=@lurus.jpg;type=image/jpeg' -F 'selfieTurn=@menoleh-kiri.jpg;type=image/jpeg'
```
```json
200 {"data": {"token": "eyJ…", "expiresAt": "…", "user": {"…": "…"}}}
401 {"error": {"code": "FACE_INVALID", "message": "Wajah tidak dikenali. Gunakan password.", "details": []}}
401 {"error": {"code": "FACE_LIVENESS_FAILED", "message": "Gerakan kepala tidak sesuai instruksi. Ulangi dengan instruksi baru.", "details": []}}
401 {"error": {"code": "FACE_CHALLENGE_INVALID", "message": "Waktu verifikasi habis. Ulangi dengan instruksi baru.", "details": []}}
503 {"error": {"code": "FACE_SERVICE_UNAVAILABLE", "message": "Layanan pengenalan wajah sedang tidak tersedia. Silakan coba lagi atau gunakan password.", "details": []}}
```

### Error server
```json
500 {"error": {"code": "INTERNAL_SERVER_ERROR", "message": "Terjadi gangguan pada server. Coba lagi sebentar lagi.", "details": []}}
```
Detail teknis 5xx hanya dicatat di terminal Express (status, kode, method, path, stack), tidak dikirim ke klien.

