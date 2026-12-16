# Design v3.1 Revisi Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Memperbaiki kepala Beranda, Kelas Saya dosen, Profil (crop foto, informasi diri), dan font sesuai keputusan pengguna.

**Architecture:**
- Hanya lapisan tampilan Flutter.
- Satu helper penyimpanan lokal untuk tanda pengumuman baru.
- Satu dependensi crop native.

**Tech Stack:** Flutter, Provider, go_router, `image_cropper`, `shared_preferences`.

**Spec:** `docs/superpowers/specs/2026-12-16-desain-v3-1-revisi-design.md`

## Global Constraints
- Branch `design`. Tanpa auto-commit: setiap task berhenti dengan daftar file dan pesan commit.
- Jangan `dart format` file lama. Backend tidak berubah.
- **Font:**
  - `AppFonts.display` = 'Satoshi';
  - `AppFonts.ui` = 'InstrumentSans';
  - `AppFonts.mono` = 'AtkinsonMono'.
- **Sapaan:** `'${greetingFor(now)}, ${firstName}!'`.
- **Lonceng:** tooltip 'Pengumuman', atau 'Pengumuman, ada yang baru' bila titik tampil. Kunci penyimpanan `announcements.lastSeenAt.<userId>`.
- **Baris Kelas Saya:** judul = nama MK, subjudul = `'${code} · ${classGroupName}'`.
- **Crop:** rasio 1:1, `CropStyle.circle`, judul 'Sesuaikan foto'.
- **Verifikasi setiap task:** `cd mobile_app && flutter analyze && flutter test` → bersih dan semua PASS.

## Review Focus
- Nama hanya satu kata atau kosong: sapaan menjadi "Selamat malam!" tanpa koma ganda.
- Pengumuman kosong atau `publishedAt` null: titik tidak tampil dan tidak crash.
- Pengguna membatalkan crop: tidak ada unggahan dan tidak ada snackbar error.
- Nama MK panjang di 360 dp dengan font 1.3×: dua baris, lalu ellipsis, tanpa overflow.
- Pengguna lain di HP yang sama: tanda "baru" disimpan per user id.

---

### Task 1: Font Satoshi + Instrument Sans

**Files:**
- Modify: `mobile_app/pubspec.yaml`, `mobile_app/lib/core/theme/app_theme.dart`, `mobile_app/test/theme_tokens_test.dart`, `mobile_app/test/core_widgets_test.dart` (assert font).
- Add: `mobile_app/assets/fonts/InstrumentSans-{Regular,Medium,SemiBold,Bold}.ttf`, `Satoshi-{Medium,Bold}.otf`, `OFL-InstrumentSans.txt`, `LICENSE-Satoshi.txt`.
- Remove: `PlusJakartaSans-*`, `OFL-PlusJakartaSans.txt`.

- [ ] **Step 1: Test.** Perbarui test font:
  - `AppFonts.display == 'Satoshi'` dan `AppFonts.ui == 'InstrumentSans'`;
  - `AppText.title.fontFamily == 'Satoshi'` dan `AppText.body.fontFamily == 'InstrumentSans'`.
- [ ] **Step 2:** Jalankan test → FAIL.
- [ ] **Step 3: Unduh font.**
  - Instrument Sans: dari repositori google/fonts (`ofl/instrumentsans`). Kalau hanya ada versi variable, ambil instance statis dari repositori upstream.
  - Satoshi: dari Fontshare (paket zip resmi).
  - Kalau unduhan Satoshi gagal: berhenti dan minta pengguna menaruh berkasnya di `assets/fonts/`.
- [ ] **Step 4:** Ubah `AppFonts`, deklarasi pubspec, dan pembagian `AppText` sesuai spec.
- [ ] **Step 5:** Jalankan analyze dan test → PASS.
- [ ] **Step 6: Commit (oleh pengguna):** `feat(ui): font Satoshi dan Instrument Sans`

### Task 2: Kepala Beranda + lonceng pengumuman

**Files:**
- Create: `mobile_app/lib/core/widgets/home_header.dart` (ditulis ulang: `HomeHeader`, `firstName`; `GradientHeader` dihapus), `mobile_app/lib/services/announcement_seen_store.dart`.
- Modify:
  - `pubspec.yaml` (`shared_preferences`);
  - `features/student/home_screen.dart`, `features/lecturer/lecturer_home_screen.dart`, `features/admin/admin_home_screen.dart`;
  - `features/home/home_info_section.dart` (callback `onAnnouncements(List)` agar layar tahu `publishedAt` terbaru);
  - `features/home/home_stats.dart` (`StatTileGrid` diganti `StatSummaryLine`).
- Test: `mobile_app/test/home_design_test.dart` (diperbarui), `design_v3_widgets_test.dart` (test `GradientHeader` diganti `HomeHeader`).

**Interfaces:**
- `String firstName(String? name)`: kata pertama, atau '' bila kosong.
- `HomeHeader({required String greeting, required String name, required bool hasNew, required VoidCallback onBell, Widget? avatar, List<StatTileData> stats = const []})`.
- `class AnnouncementSeenStore`:
  - `Future<DateTime?> lastSeen(String userId)`;
  - `Future<void> markSeen(String userId, DateTime at)`;
  - dapat diinjeksi lewat konstruktor layar Beranda (`seenStore`).
- `bool hasNewAnnouncement(List announcements, DateTime? lastSeen)`.

- [ ] **Step 1: Failing tests:**
  - `firstName('Budi Mahasiswa') == 'Budi'`, `firstName(null) == ''`;
  - sapaan untuk nama kosong = 'Selamat malam!';
  - `hasNewAnnouncement([], null) == false`;
  - `hasNewAnnouncement([{'publishedAt': '2026-12-16T10:00:00Z'}], DateTime.utc(2026,12,16,9)) == true`;
  - `hasNewAnnouncement` untuk `lastSeen` yang lebih baru = false;
  - `publishedAt` null = false;
  - `HomeHeader(hasNew: true)` → tooltip 'Pengumuman, ada yang baru' ada, dan `find.byType(DecoratedBox)` tidak menemukan latar `primary`;
  - ringkasan berisi teks 'IPK', '3.50', dan 'SKS'.
- [ ] **Step 2:** Jalankan test → FAIL.
- [ ] **Step 3: Implementasi.**
  - Ketiga Beranda dibungkus `SafeArea`, dengan `HomeHeader` di atas `ListView`.
  - Lonceng menjalankan `markSeen(now)`, lalu `context.push('/announcements')`, lalu menghitung ulang.
  - Avatar menjalankan `context.go('/profile')`. Rute diperiksa dulu di router.
  - Admin: ubin 2×2 diganti baris ringkasan.
- [ ] **Step 4:** Jalankan analyze dan test → PASS. Test lama `'3.50'`/`'124'` tetap findsOneWidget. Penyesuaian dicatat sebagai Ruling.
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): kepala beranda sederhana dengan lonceng pengumuman`

### Task 3: Kelas Saya ringkas

**Files:** Modify `mobile_app/lib/features/lecturer/lecturer_courses_screen.dart` dan `mobile_app/test/lecturer_screens_test.dart`.

- [ ] **Step 1: Test** 'Kelas Saya menampilkan nama MK dan kode · rombel':
  - `find.text('Pemrograman Mobile')` dan `find.text('TRPL301 · TRPL 3A')` → findsOneWidget;
  - 'Koordinator' dan teks jadwal → findsNothing;
  - 'Rombel perwalian' → findsNothing (tetap).
- [ ] **Step 2:** Jalankan test → FAIL.
- [ ] **Step 3:** Tulis ulang `_classRow` sesuai spec, dengan `leading: Icon(Icons.class_rounded)`. Impor yang tidak terpakai dihapus.
- [ ] **Step 4:** Jalankan analyze dan test → PASS.
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): baris Kelas Saya hanya nama MK dan rombel`

### Task 4: Profil di tengah, crop foto, informasi ber-ikon

**Files:**
- Modify: `pubspec.yaml` (`image_cropper`), `android/app/src/main/AndroidManifest.xml` (UCropActivity), `features/profile/profile_widgets.dart` (`ProfileHeader`), `features/profile/profile_photo_sheet.dart`, `features/profile/profile_about_section.dart`.
- Test: `design_v3_widgets_test.dart` (test ProfileHeader), `mobile_app/test/profile_test.dart`.

**Interfaces:**
- `typedef PhotoCropper = Future<Uint8List?> Function(String path)`. Bawaan memakai `image_cropper`; bisa diganti lewat setter statis `ProfilePhotoSheet.cropper` untuk test.

- [ ] **Step 1: Failing tests:**
  - `ProfileHeader`: `ProfileAvatar.size == 96`, nama berada di bawah avatar (`getTopLeft(nama).dy > getBottomLeft(avatar).dy`), pusat horizontal nama ≈ pusat avatar, dan 'Ganti foto' ada;
  - `ProfileAboutSection`: label 'Email' dan nilainya tampil di dua `Text` terpisah dalam `ListRow` yang sama, dan ikon `Icons.mail_outline_rounded` ada;
  - cropper palsu mengembalikan null → service unggah tidak dipanggil.
- [ ] **Step 2:** Jalankan test → FAIL.
- [ ] **Step 3:** Implementasi sesuai spec.
- [ ] **Step 4:** Jalankan analyze dan test → PASS. `flutter build apk --debug` → sukses (memastikan manifest benar).
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): profil rata tengah, crop foto, dan informasi ber-ikon`

### Task 5: Dokumen dan uji HP

**Files:** Modify `docs/DESIGN_SYSTEM.md` (font, `HomeHeader`, Kelas Saya, Profil, penyimpangan), `docs/UI_AUDIT.md` §9 (daftar uji HP diperbarui), `docs/progres.md`.

- [ ] **Step 1:** Perbarui dokumen. `GradientHeader` dan `StatTileGrid` dicatat sebagai dihapus.
- [ ] **Step 2:** Jalankan analyze dan test → PASS.
- [ ] **Step 3:** Susun daftar uji HP:
  - lonceng: tanda baru muncul, lalu hilang setelah Pengumuman dibuka;
  - crop: geser, zoom, batal;
  - layar 360 dp dengan font terbesar.
- [ ] **Step 4: Commit (oleh pengguna):** `docs: design v3.1 revisi beranda, kelas, profil, font`
