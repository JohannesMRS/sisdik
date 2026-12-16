# SISDIK — Audit UI (Design System v2, audit v3 di §9)

Dasar: [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) + checklist skill `ui-ux-pro-max` (Accessibility, Touch, Style, Typography & Color, Forms, Navigation).
Cakupan: seluruh `mobile_app/lib/core/widgets/`, `lib/core/theme/`, dan 36 file layar di `lib/features/`.
Status: **selesai (2026-12-02)**. Langkah 1–4 di §7 sudah dikerjakan dengan keputusan default di §8 (tidak ada perubahan teks, posisi, atau jumlah tombol). Hasil: `flutter analyze` bersih, 80 widget test lulus; kode di luar `build()`/helper visual identik dengan sebelum redesign (modulo penggantian nama token). Penyimpangan kecil dari rencana: `docs/DESIGN_SYSTEM.md` §14.

---

## 0. Kontrak: yang TIDAK boleh berubah

Redesign hanya menyentuh **tampilan**. Batasannya dibuat tegas agar bisa diperiksa lewat diff.

### 0.1 Dikunci 100%
| Lapisan | Rincian |
|---|---|
| Folder di luar UI | `lib/services/`, `lib/providers/`, `lib/routes/`, `lib/core/api_client.dart`, `validators.dart`, `formatters.dart`, `lib/config/` tidak disentuh sama sekali. |
| Field state | Semua field `State` (`loading`, `error`, `uploading`, `progress`, `file`, `saving`, `selected`, `semester`, `term`, `programId`, `busy`, `serviceAvailable`, `biometricBusy`, dst.) beserta nilai awalnya. |
| Method logika | Semua method selain `build()` dan helper widget murni: `_load`, `_refreshProfile`, `_submit`, `_save`, `_pickFile`, `_pickDeadline`, `_delete`, `_openFile`, `_toggleBiometric`, `_logout`, `_enroll`, `_checkService`, `_toggle`, `_open`, `_onSearch`, `_addLecturer`, `_removeLecturer`, `_resetPassword`, `_toggleActive`, `login`, `loginWithFace`, `submit`, `ProfilePhotoSheet._pick/_delete`, `ConfirmDialog.show` (signature dan nilai kembali). |
| Percabangan render | Urutan `loading → error → empty → data`, syarat `error != null && data == null`, `file == null \|\| uploading`, `locked`, `isEdit`, `biometricSupported`, `showFaceCamera`, `serviceAvailable == null/true/false`, `widget.enrolled`. |
| Aksi tombol | Setiap `onPressed`/`onTap`/`onChanged`/`onSelected`/`onRefresh` tetap memanggil fungsi yang sama dengan argumen yang sama, termasuk pola `await context.push(...)` lalu `_load()`. Kondisi nonaktif (`loading ? null : ...`, `busy ? null : ...`) tetap. |
| Teks | Semua string yang tampil (judul, label tombol, pesan error/empty, isi dialog, snackbar). Test memakai ±140 `find.text`. |
| Identitas widget untuk test | `Key('studyProgramField')`, `Key('semesterField')`, `Key('programFilter')`, `ValueKey('term-$semester')`; tipe `ChoiceChip`, `TextField` (urutan indeks), `ListView`, `LoginIllustration`, `AnimatedContainer` di `StepDots`; ikon `Icons.check_circle_rounded` (aturan password, 5 buah), `Icons.lock_rounded` (MK terkunci), `Icons.inbox_rounded` (ikon bawaan `EmptyState`). |
| Navigasi | Rute, `context.push/go/pop`, isi tab bawah per peran, `RefreshIndicator` di setiap layar yang sudah memakainya. |

### 0.2 Boleh berubah
- `app_theme.dart` (token, `ThemeData`, font).
- Tampilan widget di `lib/core/widgets/` dan helper visual per layar (`_AssignmentCard`, `_tile`, `_tag`, `_option`, `_rule`, `AdminMenuCard`, `AdminIconBox`, `ProfileHeader`, `ProfileMenuTile`, `PasswordHistoryCard`), selama parameter publik dan callback-nya sama.
- Susunan widget, padding, warna, ukuran, dan ikon dekoratif di dalam `build()`.
- Widget pembungkus baru (`ListGroup`, `ListRow`, `KeyValue`, `AssignmentRow`) yang hanya menerima data dan callback.

### 0.3 Cara memastikan
1. `git diff --stat -- mobile_app/lib/services mobile_app/lib/providers mobile_app/lib/routes mobile_app/lib/core/api_client.dart mobile_app/lib/core/validators.dart mobile_app/lib/core/formatters.dart` harus **kosong**.
2. Review diff per file: hunk hanya boleh berada di dalam `build()` atau helper visual yang disebut di 0.2.
3. `flutter analyze` bersih dan `flutter test` lulus **tanpa mengubah file test**. Bila sebuah test gagal karena perubahan visual, laporkan dulu dan jangan langsung ubah test-nya.

---

## 1. Temuan lintas layar

Prioritas mengikuti skill: P1 Accessibility, P2 Touch, P4 Style, P6 Typography & Color, P8 Forms.

| # | Prio | Temuan | Lokasi | Perbaikan |
|---|---|---|---|---|
| G1 | P1 | Warna status gagal kontras: warning `#F59E0B` **2.15:1**, success `#16A34A` **3.30:1**, keduanya sebagai teks 12px. | `StatusText` lewat `AssignmentStatus`, `_rule`, `FaceEnrollmentSection` | Ganti token: `amber #B45309` (5.0:1), `success #15803D` (5.0:1), `danger #B42318` (6.6:1). |
| G2 | P1 | Teks isi 14px, teks pendukung 12px, dan satu label **11px**. | `AppText.body/support`, `semester_courses_screen.dart` `_tag` | Skala baru: body 16, label 14, caption 13; tidak ada teks di bawah 12. |
| G3 | P1 | Tepi input `#E2E8F0` di atas putih ±1.2:1, jadi batas field hampir tak terlihat (non-text contrast minimal 3:1). | `inputDecorationTheme` | Tepi input memakai `outline #8C8F94` (3.2:1); `hairline` khusus garis pemisah. |
| G4 | P1 | Error form kadang hanya berupa teks merah tanpa ikon (informasi hanya lewat warna). | `FormErrorText` (admin) vs `StatusText` (layar lain) | Satukan: `FormErrorText` dirender seperti `StatusText` (ikon + teks `danger`), parameter `message` tetap. |
| G5 | P1 | Animasi tidak menghormati *reduce motion*. | `FadeSlideIn` (550ms, offset 16), `LoginIllustration` (loop 3 detik), shimmer `SkeletonBox` | Bila `MediaQuery.disableAnimationsOf(context)`, tampilkan langsung keadaan akhir dan bekukan ilustrasi di frame 0. Durasi `FadeSlideIn` 280ms dengan offset 8. |
| G6 | P2 | Tombol aksi di `SectionHeader` tingginya 40 (< 48). | `section_header.dart` `minimumSize: Size(48, 40)` | Tinggi minimum 48. |
| G7 | P4 | Satu kartu ber-shadow untuk setiap item: ±30 pemakaian `AppCard` untuk item list. | Hampir semua layar | Ganti dengan `ListGroup` (satu permukaan per kelompok, dipisah `hairline`). Hapus `subtleShadow` dari kartu. |
| G8 | P4 | Ikon di dalam kotak/lingkaran biru muda (pola dashboard template). | `InfoTile`, `ProfileMenuTile`, `AdminIconBox`, ikon MK di Courses, `EmptyState`, `ErrorState`, header Lupa Password, Splash | Ikon polos `inkMuted` 20px, atau dihapus bila hanya dekoratif. |
| G9 | P4 | Kartu header berlatar `primaryLight` sebagai penanda halaman. | Detail MK mahasiswa & dosen, info Ganti Password | Header tipografis tanpa latar; pemberitahuan memakai baris `navySoft` tanpa kartu. |
| G10 | P6 | Hex dan font mentah di luar tema. | `ProfileAvatar` (`fontFamily: 'Manrope'`), `LoginIllustration` (`Color(0xFF93C5FD)`, `AppColors.warning`), `_tag` (`fontSize: 11`), `FaceEnrollmentSection` (`SizedBox(height: 4/8)`, `Text` tanpa gaya) | Semua lewat token/`Theme.of(context)`. |
| G11 | P6 | Warna "primary" dipakai untuk hal yang bukan aksi: kode MK, jumlah pengumpulan, "Versi terbaru". | Home, Detail Tugas, Pengumpulan, Prodi | Navy hanya untuk elemen yang bisa ditekan. Kode MK memakai `data` `inkMuted`; jumlah pengumpulan menjadi meta netral. |
| G12 | P6 | Status yang sama tampil dengan warna berbeda: "Versi terbaru" biru di mahasiswa, hijau di dosen. | `assignment_detail_screen.dart`, `submission_list_screen.dart` | Samakan: ikon `verified` + `success`. |
| G13 | P6 | NIM, NIP, kode MK, IPK, dan jam memakai font isi biasa. | Semua layar | Font `data` (Atkinson Mono, angka tabular). |
| G14 | P4 | Skeleton berbentuk kartu generik (`Card` 3 baris) yang tidak sesuai dengan bentuk konten. | `SkeletonCard` | `SkeletonCard` mengikuti bentuk `ListRow`/`AssignmentRow`. API widget tetap (tanpa parameter wajib baru). |
| G15 | P4 | Dialog konfirmasi: ikon dekoratif di atas, dan aksi destruktif hanya berupa TextButton merah yang setara dengan "Batal". | `confirm_dialog.dart` | Hapus ikon. "Batal" sebagai TextButton `inkMuted`; aksi utama sebagai tombol terisi (`navy`, atau `danger` bila `destructive`). Nilai `true/false` tetap. |
| G16 | P4 | Bottom sheet radius 24 dan handle 40 tidak konsisten dengan dialog. | `app_bottom_sheet.dart` | Radius atas 12, handle 32×4 `hairline`. |
| G17 | P9 | Tab aktif ditandai pil biru muda, gaya bawaan M3 yang generik. | `app_bottom_nav.dart` | `indicatorColor: transparent`; aktif = ikon *filled* + label 600 `navy`, nonaktif = ikon *outlined* + `inkMuted`. `destinations` dan `onTap` tetap. |

---

## 2. Widget inti (`lib/core/widgets/`)

| File | Perubahan visual | Tetap |
|---|---|---|
| `app_card.dart` | Tanpa shadow, radius 12, tepi `hairline`, latar tekan `surfaceSunken`. Hanya dipakai untuk blok tunggal; list pindah ke `ListGroup`. | Parameter `child/onTap/padding/color`. |
| *(baru)* `list_group.dart` | `ListGroup(children)` + `ListRow(leading?, title, subtitle?, trailing?, onTap?)`, tinggi minimum 56, garis pemisah inset 16. | — |
| *(baru)* `key_value.dart` | Label `caption` di atas nilai; nilai mono bila `isData`. Pengganti `InfoTile` di layar. | — |
| `info_tile.dart` | Hapus kotak ikon dan jadikan pembungkus tipis ke `KeyValue`, supaya pemakaian lama tetap jalan selama migrasi. | Parameter `label/value/icon` (ikon diabaikan atau tampil polos). |
| `primary_button.dart` | Navy, radius 8, skala tekan 0.98. Spinner putih 18 tetap. | Logika `pressed`, `enabled`, `loading`. |
| `secondary_button.dart` | Tepi `outline`, teks `ink`; destruktif: tepi dan teks `danger`. | Parameter dan `onPressed`. |
| `app_text_field.dart` | Label `label` 14/500; field 52px; `prefixIcon` tidak lagi dirender (parameter tetap diterima agar pemanggil tidak berubah). Tepi `outline`, fokus 2px `navy`. | Semua parameter; jumlah dan urutan `TextField` tetap. |
| `status_text.dart` | Teks `caption` 13/500. | API. |
| `assignment_status.dart` | Warna baru (G1); ikon *outlined* kecuali selesai. | Pemetaan string → status. |
| `empty_state.dart` / `error_state.dart` | Ikon 32px polos tanpa lingkaran; judul `bodyStrong`; lebar teks maksimal 280. | Ikon bawaan `Icons.inbox_rounded`; tombol "Coba lagi" + `onRetry`. |
| `skeleton_box.dart` | Warna `surfaceSunken` → `paper`; `SkeletonCard` berbentuk baris (G14); shimmer berhenti saat *reduce motion*. | Nama kelas dan konstruktor tanpa argumen. |
| `section_header.dart` | Judul `heading` 18/700; varian `overline` untuk label grup; tombol aksi 48 (G6). | `title/actionLabel/onAction`. |
| `confirm_dialog.dart` | Lihat G15. | Signature `show(...)`, `barrierDismissible: false`, nilai kembali. |
| `app_bottom_sheet.dart` | Lihat G16. | `isScrollControlled`, inset keyboard. |
| `app_bottom_nav.dart` | Lihat G17; tinggi 64, garis atas `hairline`. | API. |
| `profile_avatar.dart` | Inisial memakai font UI dari tema; latar `navySoft`, teks `navy`. | Logika foto/fallback/`errorBuilder`. |
| `fade_slide_in.dart` | 280ms, offset 8, menghormati *reduce motion*. | Parameter `delay/duration/child`. |
| `step_dots.dart` | Warna `navy`/`hairline`. | `AnimatedContainer`, label semantik. |

---

## 3. Layar mahasiswa

### S1 Home — `student/home_screen.dart`
**Hierarki sekarang:** avatar + sapaan 12px + nama 24px → kartu info (3 InfoTile berikon) → "Tugas terbaru" → kartu tugas (kode MK biru, judul, deskripsi 2 baris, deadline, status).
**Perubahan:**
- Sapaan `caption` + nama `display` (Crimson 28); avatar 40 rata kanan, sejajar dengan judul.
- Kartu info → satu baris `KeyValue` tanpa kartu: `NIM │ Prodi │ IPK`, nilai mono, pemisah garis vertikal.
- Kartu tugas → `AssignmentRow` di dalam satu `ListGroup`: kolom tanggal di kiri, kode·nama MK, judul, status. Deskripsi **tidak** ditampilkan di list (tersedia di Detail Tugas) agar daftar bisa dipindai.
- Tanggal deadline berwarna `amber` bila < 24 jam dan status belum dikumpulkan. Ini hanya perhitungan tampilan dari `parseDeadline` yang sudah ada.

**Dikunci:** `_load` (profil + tugas paralel), `_refreshProfile`, `RefreshIndicator`, navigasi `/assignments/{id}`, `FadeSlideIn` bertahap, teks empty/error.

### S2 Courses — `student/courses_screen.dart`
**Sekarang:** judul semester 18 → term 12 → kartu berisi ListTile dengan ikon buku dalam kotak biru 44px.
**Perubahan:** label grup `overline` "SEMESTER 3 · 2025/2026 Ganjil" di luar grup; `ListGroup` per semester; baris: nama MK `bodyStrong`, `IF301 · 3 SKS` mono `caption`, chevron. Ikon buku dihapus.
**Dikunci:** `_load`, struktur `semesters[].courses[]`, navigasi `/courses/{id}`.

### S3 Detail Mata Kuliah — `student/course_detail_screen.dart`
**Sekarang:** kartu latar biru muda (kode, nama 24, InfoTile dosen, InfoTile SKS) → jadwal satu kartu per sesi → tugas satu kartu per tugas.
**Perubahan:**
- Header tanpa latar: kode mono `caption` → nama `title` Crimson 22 → baris `KeyValue` Dosen / SKS / Semester.
- Jadwal: satu `ListGroup`, baris `Senin · 08.00–10.30 · R.301`, ikon dihapus.
- Tugas: `AssignmentRow` di satu `ListGroup`.
- **Inkonsistensi data tampil:** deadline di sini memakai `formatDate` (tanpa jam), padahal di layar lain `formatDateTime`. Disarankan `formatDateTime` karena jam deadline penting. Ini mengubah teks yang tampil, jadi **perlu persetujuan** (lihat §8).

**Dikunci:** `_load`, teks empty "Belum ada jadwal." / "Belum ada tugas.", navigasi ke tugas.

### S4 Detail Tugas — `student/assignment_detail_screen.dart`
**Sekarang:** kode MK biru → judul 24 → kartu (InfoTile deadline, status, deskripsi) → kartu "Kumpulkan Tugas" → satu kartu per riwayat.
**Perubahan:**
- Header: kode·MK `caption` mono → judul `title` → baris status + deadline (mono) tanpa kartu → deskripsi `body` 16, lebar baca penuh, tanpa kartu.
- Bagian kumpulkan: satu `AppCard` (blok tunggal, sah). Keterangan format `caption`; file terpilih sebagai baris nama + ukuran mono; progres upload tebal 4 dengan `navy`; urutan Secondary "Pilih/Ganti File" → Primary "Kirim" tetap.
- Riwayat: satu `ListGroup`; "Versi terbaru" memakai `success` (G12).

**Dikunci:** `_pickFile` (ekstensi, batas 10 MB), `_submit` (konfirmasi, `onProgress`, reset `file`, muat ulang), syarat tombol nonaktif, error ganda (muat vs file).

### S5 Profil — `student/profile_screen.dart` + `profile/profile_widgets.dart`
**Sekarang:** avatar 96 dengan tombol kamera bulat menempel + TextButton "Ganti foto" (dua pemicu untuk sheet yang sama) → nama → kartu 3 InfoTile → "Keamanan" (menu berikon dalam kotak) → kartu Face terpisah → riwayat dalam kartu → Keluar.
**Perubahan:**
- Header rata kiri: avatar 80 (ketuk avatar membuka `ProfilePhotoSheet.show`) + nama `display` + peran `caption`. Tombol kamera bulat dihapus; "Ganti foto" tetap sebagai tombol teks, sehingga tetap ada dua pemicu ke fungsi yang sama.
- Identitas: `KeyValue` NIM / Prodi / IPK (IPK `dataLarge`).
- `KEAMANAN`: satu `ListGroup` berisi Ganti Password, Biometric (Switch), dan **FaceEnrollmentSection sebagai baris di grup yang sama**, bukan kartu terpisah.
- `RIWAYAT PASSWORD`: `ListGroup`; tanggal mono rata kanan.
- Keluar: Destructive secondary, jarak 32.

**Dikunci:** `_load`, `applyProfile`, `_toggleBiometric` (seluruh cabang + snackbar), `_logout` + dialog, `onChanged: _load` untuk Face.

---

## 4. Layar dosen

### L1 Home — `lecturer/lecturer_home_screen.dart`
Sama dengan S1. Kartu NIP + jumlah MK → baris `KeyValue`. Kartu tugas → `AssignmentRow` versi dosen: baris status diganti meta netral `12 pengumpulan` (bukan `StatusText` biru, G11).
**Dikunci:** `Future.wait([getHomeAssignments, getCourses])`, `courseCount`, push `/lecturer/submissions/{id}` lalu `_load`.

### L2 Courses — `lecturer/lecturer_courses_screen.dart`
Satu kartu per MK + kotak ikon → satu `ListGroup`; baris: nama, `kode · SKS · Semester` mono, jadwal sebagai baris `caption` tanpa ikon kalender. Ikon buku dihapus.
**Dikunci:** `_load`, navigasi.

### L3 Detail MK — `lecturer/lecturer_course_detail_screen.dart`
- Header tanpa latar biru (seperti S3).
- Jadwal: `ListGroup`. Tugas: `ListGroup` dengan meta jumlah pengumpulan.
- **Dua tombol "Buat Tugas"** (aksi di `SectionHeader` dan `PrimaryButton` di bawah) memanggil fungsi yang sama. Keduanya **dipertahankan** sesuai kontrak; secara visual, aksi header menjadi tombol teks dan `PrimaryButton` tetap satu-satunya tombol utama di layar. Usulan menghapus salah satunya ada di §8.

**Dikunci:** kedua callback `push(.../assignments/create)` lalu `_load`.

### L4 Pengumpulan — `lecturer/submission_list_screen.dart`
**Sekarang:** kode MK biru → judul → kartu InfoTile deadline → baris tombol Ubah/Hapus → error → daftar kartu (avatar, nama, NIM·waktu, nama file biru, versi terbaru hijau, ikon unduh biru).
**Perubahan:**
- Header seperti S4; deadline sebagai `KeyValue` tanpa kartu.
- Ubah/Hapus tetap berdampingan dan setara (Secondary + Destructive), dengan jarak 24 dari header.
- Daftar: satu `ListGroup`; baris: avatar 32, nama `bodyStrong`, `NIM` mono + waktu `caption`, nama file `label` `ink` (bukan biru), "Versi terbaru" `success`, ikon unduh `inkMuted` di kanan dengan label semantik "Unduh file {nama}".
- Judul bagian "Mahasiswa mengumpulkan (n)": angka mono.
- **Catatan spesifikasi:** `ui-screens.md` L4 menaruh tombol ubah/hapus *setelah* daftar, sedangkan kode menaruhnya *sebelum* daftar. Posisi kode dipertahankan; lihat §8.

**Dikunci:** `_openFile` (unduh → tulis → `OpenFilex`), `_delete` + dialog + `pop`, push edit lalu `_load`.

### L5A Form Tugas — `lecturer/assignment_form_screen.dart`
- Ikon prefix judul/deskripsi tidak dirender (lihat `app_text_field.dart` di §2).
- Pemilih deadline: dari `AppCard` + ikon kalender biru menjadi **field baca-saja** bergaya input (label "Deadline", nilai mono, ikon kalender `inkMuted` di kanan), tetap memanggil `_pickDeadline`.
- Loading mode edit: `CircularProgressIndicator` diganti skeleton bentuk form (aturan proyek: skeleton untuk data API).

**Dikunci:** `_loadAssignment`, `_pickDeadline` (tanggal lalu jam), `_save` (create/update, validasi), `pop`.

### L5B Profil Dosen/Admin — `lecturer/lecturer_profile_screen.dart`
Sama dengan S5 (satu `KeyValue` dengan `identifierLabel`). **Dikunci:** `roleLabel`, `identifierLabel`, semua logika biometric/face/logout.

---

## 5. Layar auth

### Login — `auth/login_screen.dart`
- "SISDIK" → wordmark `display` Crimson 28 `ink` (bukan biru dengan letter-spacing); subjudul `caption`.
- Ilustrasi: warna dipetakan ke `navy`/`navySoft`/`amber`, hex `0xFF93C5FD` dihapus (G10), tinggi 120, beku saat *reduce motion* (G5).
- "Masuk ke akun Anda" `heading`; helper `caption`.
- Field tanpa ikon prefix; field NIM/NIP bergaya mono.
- Tombol "Masuk dengan Wajah (Tanpa Password — Demo Lokal)" terlalu panjang untuk satu baris di 360px dan akan terpotong ellipsis. Label tetap; tombol dibolehkan dua baris (hapus `overflow: ellipsis` di tombol sekunder atau atur `maxLines: 2`).

**Dikunci:** `login`, `loginWithFace`, `_loadBiometric`, syarat `showFaceCamera`, pemetaan error 401, rute `/forgot-password` dan `/face?...`.

### Splash — `auth/splash_screen.dart`
Kotak biru 72px berisi ikon toga putih (gaya ikon aplikasi template) → wordmark "SISDIK" Crimson + subjudul + indikator progres tipis `navy`.

### Lupa Password — `auth/forgot_password_screen.dart`
Kotak ikon kunci 56px dihapus; judul `display`; deskripsi `body` `inkMuted`. State sukses: `EmptyState` + tombol tetap.
**Dikunci:** `submit` (validasi, `POST /auth/forgot-password`), `success`.

### Ganti Password — `auth/change_password_screen.dart`
- Kartu biru muda ber-ikon perisai → baris pemberitahuan `navySoft` tanpa tepi, teks `ink`.
- Aturan password: tetap `Icons.check_circle_rounded` / `radio_button_unchecked_rounded` (dikunci test), warna `success`/`inkMuted`, teks `label` 14.
- Ikon prefix gembok tidak dirender.

**Dikunci:** `rules`, `submit`, toggle tampilkan password, `automaticallyImplyLeading`.

### Sesi Berakhir — `auth/session_expired_screen.dart`
Hanya mengikuti gaya `EmptyState`/`ConfirmDialog` baru; tanpa perubahan lokal.

### Face Enrollment — `auth/face_enrollment_section.dart`
- Dirender sebagai baris di grup KEAMANAN (lihat S5): judul status + ikon `success`/`inkMuted`, keterangan `caption`.
- `OutlinedButton` mentah diganti `SecondaryButton` (destruktif untuk Hapus); spasi pakai token; "Memeriksa layanan wajah..." bergaya `caption`.

**Dikunci:** `_checkService`, `_enroll`, `_delete` + snackbar, tiga cabang `serviceAvailable`, label `busy ? 'Menghapus...' : ...`.

### Face Camera — `auth/face_camera_screen.dart`
Layar kamera penuh; hanya token warna/teks yang diganti. Tata letak kamera tidak diubah.

### Foto Profil — `profile/profile_photo_sheet.dart`
Ikon opsi `inkMuted` (bukan biru); "Hapus foto" `danger`. **Dikunci:** `_pick`, `_delete`, dan urutan `pop` sebelum aksi.

---

## 6. Layar admin

### Home — `admin/admin_home_screen.dart`
- Header seperti S1.
- Ringkasan: kartu 4 InfoTile berikon → grid 2×2 tipografis (angka `dataLarge` mono + label `caption`), dipisah `hairline`, tanpa ikon.
- "Aksi cepat": tiga `AdminMenuCard` → satu `ListGroup` tiga baris. "3 menunggu" berwarna `amber` dengan ikon; "Tidak ada yang menunggu" `inkMuted`.

**Dikunci:** `_load` (+ `_refreshProfile`), `_open` lalu `_load`, rute tujuan.

### Kelola — `admin/admin_manage_screen.dart`
Grid 2×2 kartu dengan kotak ikon → satu `ListGroup`: baris "Mahasiswa" + jumlah mono di kanan + chevron. Teks jumlah (`'X aktif'`, `'X prodi'`, `'X MK'`) tetap.
**Dikunci:** `_open` lalu `_load`, 4 rute.

### Daftar Mahasiswa/Dosen — `admin/user_list_screen.dart`
- Pencarian: field 48 dengan ikon cari (ikon fungsional, dipertahankan).
- Satu kartu per akun → satu `ListGroup`; baris nama `bodyStrong` + NIM/NIP mono `caption`.
- **`Opacity(0.55)` untuk akun nonaktif membuatnya terlihat disabled padahal masih bisa diketuk** (skill: *Disabled States — don't confuse disabled with normal state*). Hapus opacity; status cukup `StatusText` "Nonaktif" yang sudah ada.
- FAB "Tambah": warna `navy`, radius 12 (bukan pil M3 biru muda). Padding bawah 96 tetap.

**Dikunci:** `_onSearch` (debounce), `_open`, `basePath`, hint teks.

### Daftar Mata Kuliah — `admin/course_list_screen.dart`
`ChoiceChip` semester dan dropdown prodi digaya lewat `chipTheme`/`inputDecorationTheme` (terpilih: latar `navy` teks putih; tidak terpilih: tepi `outline`). Kartu MK → `ListGroup`; meta `kode · SKS · Semester · prodi` mono.
**Dikunci:** tipe `ChoiceChip`, `Key('programFilter')`, `_load` saat filter berubah.

### Daftar Prodi — `admin/study_program_list_screen.dart`
Kartu → `ListGroup`; kode prodi mono `inkMuted` (bukan biru); ikon hapus `danger` dengan tooltip tetap (aksi destruktif, ada konfirmasi).
**Dikunci:** `ConfirmDialog` hapus, navigasi edit.

### Permintaan Reset — `admin/reset_requests_screen.dart`
Kartu → `ListGroup`; NIM/NIP mono, waktu mono. **Dikunci:** `_open(request)`.

### Detail Mahasiswa / Dosen — `admin/student_detail_screen.dart`, `lecturer_detail_screen.dart`
- Kartu header dengan judul 16 dan meta 4 item dalam satu baris (`NIM · Prodi · IPK · Aktif`) → judul `title` + baris `KeyValue` NIM / Prodi / IPK, status sebagai `StatusText`.
- Kelompok semester/MK diampu → `ListGroup`.
- `account_actions.dart`: tiga `SecondaryButton` bertumpuk → `ListGroup` "Edit data" dan "Reset password" (baris dengan chevron), lalu "Nonaktifkan akun" sebagai Destructive terpisah 24px. "Aktifkan akun" tetap non-destruktif.

**Dikunci:** `_resetPassword`, `_toggleActive` + dialog, `editLocation` lalu `onChanged`.

### Detail Mata Kuliah (admin) — `admin/course_detail_screen.dart`
- Header seperti di atas; "n mahasiswa" sebagai `KeyValue`.
- Dosen pengampu: `ListGroup`. Tombol lepas: ikon `close` merah diganti ikon `person_remove` `danger` dengan tooltip "Lepas dosen" tetap (ikon X merah terbaca sebagai "tutup").
- Bagian "Data": Edit (secondary) dan Hapus (destructive) + catatan `caption`.

**Dikunci:** `_addLecturer` (bottom sheet pilihan), `_removeLecturer` + dialog, `_delete`.

### Atur Mata Kuliah — `admin/semester_courses_screen.dart`
- **`_tag` ("Umum", "Prodi lain") adalah badge berukuran 11px.** Ini melanggar aturan proyek "tanpa badge" dan batas ukuran teks. Ganti dengan teks di baris meta: `IF301 · 3 SKS · Umum` (`caption`, "Umum"/"Prodi lain" berwarna `inkMuted` 500).
- Satu kartu per opsi → satu `ListGroup`; baris checkbox 56px, seluruh baris dapat diketuk (tetap `onTap: _toggle`).
- Ikon `lock_rounded` + tooltip tetap (dikunci test).
- Tombol "Simpan (n MK · x SKS)" tetap satu-satunya tombol utama. Disarankan dibuat menempel di bawah (sticky) agar tidak tertinggal di akhir list panjang; posisi berubah, fungsi tetap. **Perlu persetujuan** (§8).

**Dikunci:** `ChoiceChip` 1–8, `ValueKey('term-$semester')`, `_toggle`, `locked`, `_save`, `FormErrorText`.

### Form (Mahasiswa, Dosen, Prodi, Mata Kuliah)
- Label (`_label`, `Text(... bodyMedium)`) → gaya `label` dari tema.
- `DropdownButtonFormField` mengikuti `inputDecorationTheme` (tepi `outline`, 52px).
- Helper ("Password awal = NIM...", "Semester dan prodi terkunci...") `caption` 13 `inkMuted`, tepat di bawah field terkait.
- Jarak antar-field 20; `FormErrorText` ber-ikon (G4).
- Dialog info password awal (`showDialog` + "OK") mengikuti `dialogTheme`.

**Dikunci:** semua `_save`, validasi `errors[...]`, `Key('studyProgramField')`, `Key('semesterField')`, `locked`, `isEdit`.

---

## 7. Urutan pengerjaan
1. Token + `ThemeData` + font (`app_theme.dart`, `pubspec.yaml`), lalu jalankan `flutter test`: harus tetap hijau sebelum menyentuh layar.
2. Widget inti (§2) + widget baru `ListGroup`/`ListRow`/`KeyValue`/`AssignmentRow`, lalu `flutter test`.
3. Layar mahasiswa (§3) → dosen (§4) → auth (§5) → admin (§6), dengan `flutter test` + cek diff (§0.3) setelah tiap kelompok.
4. Hapus `subtleShadow`, alias `AppTheme.*` lama, dan `AdminIconBox` setelah tidak ada pemakai.
5. Uji manual: lebar 360px, skala teks 130%, *reduce motion* aktif.

## 8. Perlu keputusan sebelum dikerjakan
Hal-hal ini mengubah teks, posisi, atau jumlah tombol, sehingga di luar kontrak "tampilan saja":

1. **S3 deadline**: ganti `formatDate` → `formatDateTime` agar jam deadline terlihat?
2. **L3 dua tombol "Buat Tugas"**: pertahankan keduanya (default) atau sisakan satu?
3. **L4 posisi Ubah/Hapus**: tetap di atas daftar (kode sekarang) atau pindah ke bawah sesuai `ui-screens.md`?
4. **Atur Mata Kuliah**: jadikan tombol Simpan menempel di bawah layar?
5. **Judul campur bahasa**: tab "Home/Courses/Profile" vs AppBar "Mata Kuliah/Profil", sementara `ui-screens.md` menulis `Courses`/`Profile`. Teks tidak diubah di redesign ini; perlu keputusan terpisah.
6. **Admin Home vs Kelola**: keduanya menampilkan empat angka yang sama. Pertahankan, atau Home cukup menampilkan aksi cepat + permintaan reset?

---

## 9. Audit v3: Soft UI Evolution (2026-12-16)

Dasar: [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) v3 dan checklist `ui-ux-pro-max` §1–§3 serta Pre-Delivery App UI. Kontrak §0 tetap berlaku: tidak ada teks, `Key`, rute, service, atau logika `State` yang berubah.

Status:
- ✅ terbukti oleh test atau kode.
- 📱 perlu diuji di HP (daftar §9.4).

### 9.1 Aksesibilitas (§1)

| Butir | Status | Bukti |
|---|---|---|
| Kontras teks ≥ 4.5:1, non-teks ≥ 3:1 | ✅ | `theme_tokens_test` (semua pasangan di DESIGN_SYSTEM §2) |
| Warna bukan satu-satunya penanda | ✅ | Status tugas, presensi, dan reset tetap ikon + teks (`AssignmentStatus`, `StatusText`) |
| Ikon dekoratif disembunyikan | ✅ | `TonalIcon` dibungkus `ExcludeSemantics` (`design_v3_widgets_test`) |
| Label pembaca layar ubin ringkasan | ✅ | `StatTile` → "label nilai" (`design_v3_widgets_test`) |
| Urutan heading | ✅ | Nama di `GradientHeader` bertanda `header` |
| Skala font sistem | ✅ / 📱 | Grid 3 ubin di 360 dp dengan teks 1.3× tanpa overflow (`home_design_test`, `design_v3_widgets_test`); font terbesar di HP |
| Reduced motion | ✅ / 📱 | `FadeSlideIn` tanpa animasi, shimmer diam (`design_v3_widgets_test`, `core_widgets_test`) |

### 9.2 Sentuhan dan interaksi (§2)

| Butir | Status | Bukti |
|---|---|---|
| Target ≥ 48 dp | ✅ | `ListRow` tinggi ≥ 56 (juga dengan ikon tonal), tombol 52 (`design_v3_widgets_test`, `core_widgets_test`) |
| Umpan balik tekan | ✅ | Ripple `primarySoft` di `ListRow`, `AppCard`, `StatTile` |
| Loading di tombol | ✅ | `PrimaryButton` tetap menampilkan spinner dan nonaktif |
| Jarak antartarget ≥ 8 | ✅ | Jarak antarubin 12, antarbaris dipisah `Divider` |
| Area aman | ✅ / 📱 | `GradientHeader` memakai `SafeArea(bottom: false)` |

### 9.3 Performa (§3)

| Butir | Status | Bukti |
|---|---|---|
| Font lokal, tanpa unduhan saat runtime | ✅ | `assets/fonts` (4 berkas statis + OFL) |
| Skeleton saat memuat | ✅ | `SkeletonCard` di beranda dan daftar |
| Tidak ada panggilan service baru | ✅ | Ubin beranda memakai data yang sudah dimuat (`studentStats`, `lecturerStats`, `adminStats`) |
| Bayangan ringan | ✅ | Hanya dua tingkat `AppShadows`; tanpa blur atau gradasi |

### 9.4 Daftar uji visual di HP (v3.1)

Siapkan:
- Developer options › **Smallest width = 360**.
- Pengaturan › Tampilan › **Ukuran font terbesar**.
- Developer options › **Animator duration scale = Off**.

Uji setiap butir dua kali: dengan pengaturan normal, lalu dengan ketiga pengaturan di atas.

1. **Font:** judul dan sapaan memakai Satoshi (geometris), teks isi dan tombol memakai Instrument Sans, NIM/IPK/jam memakai mono. Tidak ada teks yang terpotong.
2. **Beranda (ketiga peran):**
   - satu baris "Selamat …, {nama depan}!" tanpa kotak, lonceng, dan avatar di kanan;
   - ringkasan satu baris di bawahnya;
   - mengetuk avatar membuka tab Profil.
3. **Lonceng:**
   - admin membuat pengumuman baru, lalu Beranda mahasiswa ditarik untuk muat ulang: titik merah muncul;
   - lonceng diketuk: Pengumuman terbuka;
   - kembali ke Beranda: titik hilang;
   - login dengan akun lain di HP yang sama: tandanya terpisah per akun.
4. **Kelas Saya (dosen):**
   - setiap baris hanya berisi nama MK dan `kode · rombel`, dengan tinggi seragam;
   - nama MK panjang turun ke dua baris lalu "…";
   - Detail kelas masih menampilkan jadwal dan pengampu.
5. **Profil saya (mahasiswa, dosen, admin):**
   - foto 96 di tengah, nama dan peran di bawahnya, lalu "Ganti foto";
   - identitas dan "Tentang & kontak" berupa daftar ber-ikon dengan label di atas nilai.
6. **Crop foto:**
   - Ganti foto › galeri: layar "Sesuaikan foto" dengan bingkai lingkaran;
   - foto bisa digeser, dicubit untuk diperbesar atau diperkecil, lalu disimpan: foto baru tampil;
   - ulangi lalu tekan kembali (batal): foto tidak berubah dan tidak ada pesan error;
   - ulangi lewat kamera.
7. **Profil pengguna lain** (mis. dari daftar anggota kelas):
   - kepala rata tengah dan info ber-ikon;
   - tombol "Kirim email" dan "Chat WhatsApp" berfungsi bila kontak boleh dilihat.
8. **Regresi v3:** menu Kelola admin bertone, login berupa kartu, navigasi bawah dengan pill, Peringatan Keamanan berikon emas.
