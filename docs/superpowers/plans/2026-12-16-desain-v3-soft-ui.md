# Desain v3 Soft UI Evolution: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mengganti Design System v2 (Swiss polos) dengan v3 Soft UI Evolution (navy institusional dan emas, kartu lembut, ikon tonal, Plus Jakarta Sans) tanpa mengubah logika, teks, maupun alur aplikasi.

**Architecture:** Perubahan dimulai dari token di `lib/core/theme/app_theme.dart` dan komponen di `lib/core/widgets/`, sehingga 40+ layar ikut berubah. Setelah itu layar prioritas dipoles: beranda, profil, kelas, login, dan admin. Nama token dan getter lama dipertahankan sebagai alias.

**Tech Stack:** Flutter (Material 3), Provider, go_router; font lokal OFL.

**Spec:** `docs/superpowers/specs/2026-12-16-desain-v3-soft-ui-design.md`

## Global Constraints
- **Commit:** tanpa auto-commit. Setiap task berhenti dengan daftar file dan pesan commit, lalu menunggu pengguna menjawab "sudah commit". Pengerjaan di branch `design`.
- **Kontrak `docs/UI_AUDIT.md` §0 tetap berlaku:** service, provider, route, validator, method `State`, percabangan render, teks yang tampil, `Key`, dan aksi tombol tidak berubah.
- **Format:** jangan `dart format` file lama. Setiap task diakhiri dengan `flutter analyze` (bersih) dan `flutter test` (147/147, ditambah test baru).
- **Yang dicari test dan wajib tetap ada:**
  - `ListGroup` memakai `Divider` di antara baris; `ListRow` tinggi ≥ 56 dan menampilkan chevron `Icons.chevron_right_rounded` bila bisa ditekan;
  - `KeyValue` data memakai `AppFonts.mono`, non-data memakai `AppFonts.ui`;
  - warna tanggal `AssignmentRow` mendesak `== AppColors.amber`;
  - `ConfirmDialog` memakai `FilledButton`; `PrimaryButton` berisi `ElevatedButton`; `FadeSlideIn` tanpa `TweenAnimationBuilder` saat reduced-motion; `StepDots` memakai `AnimatedContainer`;
  - `LoginIllustration`, `TextField`, `FloatingActionButton`, `ListView`, `Scrollable`, dan `RichText` tetap ada di layar yang sama.
- **Warna (hex persis dari spec):**
  - background `#F8FAFC`, surface `#FFFFFF`, muted `#E9EEF5`;
  - foreground `#0F172A`, mutedForeground `#475569`, inkDisabled `#94A3B8`;
  - border `#CBD5E1`, outline `#64748B`;
  - primary `#1E3A5F`, primaryPressed `#152B47`, primarySoft `#E0E7F1`;
  - secondary `#2563EB`, secondarySoft `#EFF6FF`;
  - gold `#A16207`, goldSoft `#FFFBEB`;
  - success `#15803D`, successSoft `#F0FDF4`;
  - danger `#B91C1C`, dangerSoft `#FEF2F2`.
- **Alias wajib:** `paper` = background, `surfaceSunken` = muted, `ink` = foreground, `inkMuted` = mutedForeground, `hairline` = border, `navy` = primary, `navyPressed` = primaryPressed, `navySoft` = primarySoft, `amber` = gold, `amberSoft` = goldSoft.
- **Radius:** sm 8, md 12, lg 16, xl 24.
- **Bayangan:**
  - `AppShadows.card` = `[BoxShadow(0,1,blur 2, #0F172A α0.04), BoxShadow(0,4,blur 12, #0F172A α0.06)]`;
  - `AppShadows.raised` = `[BoxShadow(0,2,blur 4, α0.06), BoxShadow(0,8,blur 24, α0.08)]`.
- **Gerak:** `AppMotion.fast` 150 ms, `base` 200 ms, `slow` 300 ms. Nilai `pageEnter` dan `pageExit` lama dipertahankan. Stagger 40 ms per item, maksimal 8 item.
- **Font:** `AppFonts.ui` dan `AppFonts.display` = `'PlusJakartaSans'`; `AppFonts.mono` tetap `'AtkinsonMono'`.
- **Larangan:** emoji sebagai ikon, gradasi (termasuk ungu), glassmorphism, dan warna sebagai satu-satunya penanda status.

## Review Focus
1. **Teks besar (skala font sistem 1,3):** `StatTile` dan header beranda tidak overflow di lebar 360 dp. Diuji di Task 2–3 dengan `textScaler` 1.3 dan lebar 360.
2. **Reduced-motion:** shimmer skeleton, stagger, dan tekan berskala tidak beranimasi. Diuji di Task 2.
3. **Area sentuh:** `ListRow` ≥ 56, tombol ≥ 52, `TonalIcon` di dalam baris tidak memperkecil area tekan. Diuji di Task 2.
4. **Ubin ringkasan:** data yang null atau tidak ada tidak menampilkan "null" atau "-" palsu; ubin itu disembunyikan. Diuji di Task 3.
5. **Kontras:** emas dan merah di atas latar lembut tetap ≥ 4.5:1. Diuji di Task 1 lewat test hitung kontras token.

---

### Task 1: Token, font, dan ThemeData

**Files:**
- Modify: `mobile_app/lib/core/theme/app_theme.dart`, `mobile_app/pubspec.yaml`
- Create: `mobile_app/assets/fonts/PlusJakartaSans-{Regular,Medium,SemiBold,Bold}.ttf`, `mobile_app/assets/fonts/OFL-PlusJakartaSans.txt`
- Delete: `CrimsonPro-SemiBold.ttf`, `AtkinsonHyperlegibleNext-*.ttf` dan file OFL-nya, setelah dipastikan tidak dirujuk lagi
- Test: `mobile_app/test/theme_tokens_test.dart`

**Interfaces:**
- Produces:
  - `AppColors` (semua token dan alias di Global Constraints);
  - `AppRadius.{sm,md,lg,xl}`, `AppShadows.{card,raised}`, `AppMotion.{fast,base,slow,pageEnter,pageExit}`, `AppIconSize.{sm 20, md 24}`;
  - `AppFonts.{ui,display,mono}`;
  - `AppText.*` dengan getter yang sama seperti sekarang ditambah `statValue` (mono 22/700);
  - fungsi publik `double contrastRatio(Color a, Color b)` (rumus WCAG) di `app_theme.dart`.

- [ ] **Step 1: Failing test (`theme_tokens_test.dart`):**
  - `contrastRatio(AppColors.foreground, AppColors.background) > 17`;
  - `AppColors.gold` di surface ≥ 4.5 dan di goldSoft ≥ 4.5;
  - `AppColors.danger` di dangerSoft ≥ 4.5; `AppColors.secondary` di secondarySoft ≥ 4.5; `AppColors.success` di successSoft ≥ 4.5;
  - `AppColors.mutedForeground` di muted ≥ 4.5; `AppColors.outline` di surface ≥ 3;
  - putih di atas primary ≥ 4.5;
  - alias identik, mis. `AppColors.navy == AppColors.primary`;
  - `AppFonts.ui == 'PlusJakartaSans'`;
  - `AppTheme.light.scaffoldBackgroundColor == AppColors.background`.
- [ ] **Step 2:** `flutter test test/theme_tokens_test.dart` → FAIL.
- [ ] **Step 3: Unduh font.** Ambil Plus Jakarta Sans static (Regular 400, Medium 500, SemiBold 600, Bold 700) dan `OFL.txt` dari repositori resmi `google/fonts` (`ofl/plusjakartasans`). Kalau di sana hanya ada variable font, pakai rilis statis resmi dari repo `tokotype/PlusJakartaSans`. Verifikasi dengan `file` (TrueType) dan simpan ke `assets/fonts`.
- [ ] **Step 4: Daftarkan font dan perbarui token.**
  - Daftarkan family `PlusJakartaSans` di `pubspec.yaml` dan hapus family `CrimsonPro` dan `AtkinsonNext`.
  - Ganti nilai token.
  - `ThemeData`:
    - `colorScheme` diperbarui (primary, secondary = `secondary`, tertiary = gold, error = danger, surface, outline, outlineVariant = border);
    - `cardTheme` (elevation 0, radius 16);
    - `inputDecorationTheme` (filled `muted`, radius 12, enabledBorder `outline` 1, focusedBorder primary 2, errorBorder danger);
    - `elevatedButtonTheme` (tinggi minimal 52, radius 12);
    - `filledButtonTheme`, `outlinedButtonTheme` (tepi outline), `textButtonTheme` (secondary);
    - `navigationBarTheme` (indikator pill `primarySoft`, label selalu tampil, ikon aktif primary);
    - `appBarTheme` (latar background, tanpa scrolledUnder tint, judul heading);
    - `chipTheme` (radius 8, terpilih primarySoft);
    - `bottomSheetTheme` (radius atas 24);
    - `dialogTheme` (radius 16), `snackBarTheme` (floating, radius 12).
- [ ] **Step 5:** `grep -rn "CrimsonPro\|AtkinsonNext" lib` harus kosong. `flutter analyze && flutter test` → bersih dan semua PASS.
- [ ] **Step 6: Commit (oleh pengguna):** `feat(ui): token desain v3, font Plus Jakarta Sans, dan tema`

### Task 2: Komponen bersama dan komponen baru

**Files:**
- Create: `mobile_app/lib/core/widgets/tonal_icon.dart`, `stat_tile.dart`, `home_header.dart` (komponen `GradientHeader`)
- Modify: `app_card.dart`, `list_group.dart`, `primary_button.dart`, `secondary_button.dart`, `app_text_field.dart`, `section_header.dart`, `empty_state.dart`, `skeleton_box.dart`, `app_bottom_nav.dart`, `app_bottom_sheet.dart`, `profile_avatar.dart`, `key_value.dart`, `status_text.dart`, `assignment_row.dart`, `fade_slide_in.dart`, `error_state.dart` (semua di `lib/core/widgets/`)
- Test: `mobile_app/test/design_v3_widgets_test.dart`

**Interfaces:**
- Consumes: token dari Task 1.
- Produces:
  - `enum Tone { primary, secondary, gold, success, danger }`;
  - `TonalIcon({required IconData icon, Tone tone = Tone.primary, double size = 40})`: wadah radius 12 berlatar `*Soft`, ikon 20, `ExcludeSemantics`;
  - `StatTile({required IconData icon, required String label, required String value, Tone tone = Tone.primary, VoidCallback? onTap})`: kartu surface radius 16 dengan `AppShadows.card`, nilai memakai `AppText.statValue`, `Semantics(label: '$label $value')`;
  - `GradientHeader({required String greeting, required String name, String? subtitle, Widget? trailing, Widget? bottom})`: latar primary polos, sudut bawah radius 24, teks putih, `SafeArea(bottom: false)`;
  - `String greetingFor(DateTime now)` di `home_header.dart`: jam 4–10 "Selamat pagi", 11–14 "Selamat siang", 15–17 "Selamat sore", lainnya "Selamat malam";
  - `staggerDelay(int index)` di `fade_slide_in.dart`: `min(index, 8) * 40 ms` dibanding total durasi (dipakai sebagai `delay` 0–1);
  - `ListRow`: kalau `leading` adalah `Icon` biasa, otomatis dibungkus `TonalIcon(tone: primary)`. Parameter publik baru yang opsional: `Tone? leadingTone`.

- [ ] **Step 1: Failing tests (`design_v3_widgets_test.dart`):**
  - `TonalIcon(tone: gold)` → `DecoratedBox` dengan warna `AppColors.goldSoft` dan ikon berwarna `AppColors.gold`;
  - `ListRow(leading: Icon(Icons.lock))` → ada `TonalIcon`, tinggi ≥ 56, tetap ada `Divider` di `ListGroup` dua baris;
  - `StatTile(label: 'IPK', value: '3.62')` → teks `3.62` memakai `AppFonts.mono`, ada semantik "IPK 3.62"; dengan `onTap` → ketuk memanggil callback;
  - `StatTile` di lebar 360 dengan `textScaler` 1.3 dalam `Row` berisi 3 `Expanded` → tidak ada overflow (`tester.takeException()` null);
  - `GradientHeader` → `DecoratedBox` berwarna `AppColors.primary`, teks nama putih, tidak ada `LinearGradient`;
  - `greetingFor`: jam 7 → "Selamat pagi", 12 → "Selamat siang", 16 → "Selamat sore", 21 → "Selamat malam";
  - `SkeletonBox` saat reduced-motion → tanpa `AnimatedBuilder` atau ticker berjalan (`tester.binding.hasScheduledFrame` false setelah pump);
  - `PrimaryButton` → tinggi ≥ 52, masih berisi `ElevatedButton`;
  - `EmptyState` → ada `TonalIcon` dengan `size` 64.
- [ ] **Step 2:** `flutter test test/design_v3_widgets_test.dart` → FAIL.
- [ ] **Step 3: Implementasi.**
  - `ListGroup` dan `AppCard`: `DecoratedBox(color: surface, radius 16, boxShadow: AppShadows.card)` tanpa border. `Divider` warna border dengan indent 68 bila baris punya leading.
  - `ListRow`: ripple `primarySoft`, `splashColor` tidak transparan.
  - `AppBottomNav`: hapus border atas; gaya dari tema.
  - `SkeletonBox`: shimmer dengan `AnimationController` 1200 ms yang hanya berjalan bila animasi aktif.
  - `ProfileAvatar`: cincin putih 3 px dan `AppShadows.card`.
  - `AssignmentRow`: kolom tanggal di wadah `goldSoft` bila mendesak (warna teks tetap `AppColors.amber`).
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih dan semua PASS (test lama `design_system_widgets_test` dan `core_widgets_test` tetap lulus tanpa diubah).
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): komponen soft UI, ikon tonal, ubin ringkasan, dan header beranda`

### Task 3: Beranda ketiga peran

**Files:**
- Modify: `mobile_app/lib/features/student/home_screen.dart`, `lib/features/lecturer/lecturer_home_screen.dart`, `lib/features/admin/admin_home_screen.dart`, `lib/features/home/home_info_section.dart`
- Test: `mobile_app/test/home_design_test.dart`, ditambah penyesuaian tata letak di test beranda yang ada bila perlu (dicatat)

**Interfaces:**
- Consumes: `GradientHeader`, `greetingFor`, `StatTile`, `TonalIcon`, `staggerDelay` (Task 2).
- Produces:
  - `List<StatTileData> studentStats(Map profile, List assignments)`;
  - `lecturerStats(List classes, List todaySchedule)`;
  - `adminStats(Map summary)`.

  Semua di file layar masing-masing (top-level, dapat diuji). `StatTileData {IconData icon, String label, String value, Tone tone}`. Data null atau tidak ada berarti ubinnya tidak ikut.
- Nilai ubin:
  - mahasiswa: IPK (`formatGpa(profile['gpa'])`, dilewati bila gpa null), "SKS lulus" (`totalCredits`), "Tugas aktif" (tugas yang belum dikumpulkan dan belum lewat deadline, dari data yang sudah dimuat layar);
  - dosen: "Kelas aktif" (jumlah kelas periode aktif), "Hari ini" (jumlah `todaySchedule`);
  - admin: "Mahasiswa" (`summary['students']`), "Dosen" (`summary['lecturers']`).
- Layar memakai data yang **sudah dimuat** sekarang; tidak ada panggilan service baru.

- [ ] **Step 1: Failing tests:**
  - `studentStats({'gpa': null, 'totalCredits': 42}, [])` → tidak ada label "IPK", ada "SKS lulus"/"42";
  - `adminStats({'students': 120, 'lecturers': 8})` → 2 ubin;
  - widget beranda mahasiswa dengan fake → ada teks `greetingFor(now)`, nama mahasiswa di header, dan ubin "SKS lulus";
  - jadwal hari ini (dari `FakeHomeService` yang sudah ada di `home_calendar_test.dart`) tampil sebagai baris garis waktu dengan teks `08:00` dan `Algoritma`. Teks lama `'08:00–09:40 · TRPL301 · A101'` **tetap ada** sebagai label semantik atau subjudul, karena dicari test lama.
- [ ] **Step 2:** `flutter test test/home_design_test.dart` → FAIL.
- [ ] **Step 3:** Implementasi. `Scaffold` beranda tanpa AppBar (header menggantikannya). `ListView` tetap dipakai dan `RefreshIndicator` tetap ada. Seksi `HomeInfoSection` berupa kartu (`ListGroup`) dengan `SectionHeader` dan "Lihat semua" yang tetap sama.
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih dan semua PASS.
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): beranda soft UI dengan header, ringkasan, dan garis waktu jadwal`

### Task 4: Profil, kelas, tugas, presensi, dan nilai

**Files:**
- Modify:
  - `lib/features/profile/profile_widgets.dart` (`ProfileHeader` menjadi kartu, `ProfileMenuTile` dengan tone, `PasswordHistoryCard`), `profile_about_section.dart`, `user_profile_screen.dart`, `activity_screen.dart`;
  - `lib/features/student/{profile_screen,courses_screen,course_detail_screen,assignment_detail_screen,transcript_screen,attendance_card}.dart`;
  - `lib/features/lecturer/{lecturer_profile_screen,lecturer_courses_screen,lecturer_course_detail_screen,attendance_session_screen,final_grades_screen,advisee_screen,weekly_schedule_screen}.dart`.
- Test: tambahan di `mobile_app/test/design_v3_widgets_test.dart`

**Interfaces:**
- Consumes: komponen dari Task 2.
- Produces: `ProfileMenuTile` mendapat parameter opsional `Tone tone = Tone.primary` (default aman bagi pemanggil lama).

- [ ] **Step 1: Failing tests:**
  - `ProfileHeader` dalam `MultiProvider` (AuthProvider) → dibungkus kartu (`AppShadows.card`), teks "Ganti foto" tetap ada;
  - `ProfileMenuTile(tone: Tone.gold, ...)` → `TonalIcon` dengan warna goldSoft;
  - tombol "Keluar" tetap `SecondaryButton` destructive.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3: Implementasi.** Hanya tampilan: bungkus grup dengan `ListGroup` bergaya kartu dan beri tone ikon per menu.
  - Keamanan: gold untuk Ganti Password dan Aktivitas akun, primary untuk Biometric.
  - Akademik: secondary.
  - Kode MK memakai `AppText.data`. Status tugas tetap berupa ikon dan teks.
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih dan semua PASS. Penyesuaian test yang murni karena tata letak dicatat sebagai Ruling.
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): profil, kelas, tugas, presensi, dan nilai bergaya soft UI`

### Task 5: Login, Kelola admin, dan layar admin

**Files:**
- Modify:
  - `lib/features/auth/{login_screen,change_password_screen,forgot_password_screen,splash_screen,session_expired_screen}.dart`, `lib/features/auth/widgets/*`;
  - `lib/features/admin/admin_manage_screen.dart` (`_tile` dengan `TonalIcon` dan tone per kategori), `admin_widgets.dart` (`AdminMenuCard`), `security_alerts_screen.dart`, serta daftar dan detail admin yang memakai `ListRow`;
  - `lib/features/announcements/*`, `lib/features/calendar/*` (hanya penyesuaian kartu bila perlu).
- Test: tambahan di `mobile_app/test/design_v3_widgets_test.dart`

**Interfaces:**
- Consumes: komponen dari Task 2.
- Tone menu Kelola:
  - Mahasiswa, Rombel, Dosen, Prodi, Mata Kuliah, Periode, Kalender: `primary`;
  - Admin Prodi, Jabatan Dosen: `secondary`;
  - Import Nilai Lama, Pengumuman: `success`;
  - Peringatan Keamanan: `gold`.

- [ ] **Step 1: Failing test:** `AdminManageScreen` dengan fake (pola `home_calendar_test.dart` `FakeAdminService`) → baris "Peringatan Keamanan" memiliki `TonalIcon` tone gold, dan baris "Mahasiswa" tone primary.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3: Implementasi.**
  - Login: kartu form putih di atas latar background. `LoginIllustration` tetap ada, dengan warna disesuaikan ke token.
  - Ikon peringatan di `SecurityAlertsScreen` memakai `TonalIcon(tone: gold)`.
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih dan semua PASS.
- [ ] **Step 5: Commit (oleh pengguna):** `feat(ui): login dan menu admin bergaya soft UI`

### Task 6: Dokumen dan uji visual

**Files:**
- Modify: `docs/DESIGN_SYSTEM.md` (ditulis ulang menjadi v3; isi v2 diringkas di bagian "Riwayat"), `docs/UI_AUDIT.md` (bagian "Audit v3"), `docs/progres.md` (log perubahan)

- [ ] **Step 1: `DESIGN_SYSTEM.md` v3.** Isinya:
  - arah;
  - tabel token dengan kontras dari spec, divalidasi oleh `theme_tokens_test`;
  - radius, bayangan, gerak, dan tipografi;
  - katalog komponen beserta tone;
  - larangan;
  - penyimpangan dari saran skill.
- [ ] **Step 2: `UI_AUDIT.md`.** Checklist ui-ux-pro-max §1–§3 (aksesibilitas, sentuhan, performa) dan Pre-Delivery App UI, masing-masing berstatus dan berbukti (nama test atau langkah uji HP).
- [ ] **Step 3:** `flutter analyze && flutter test` dan `cd ../backend-api && npm test` (sanity check) → semua PASS.
- [ ] **Step 4: Daftar uji visual di HP untuk pengguna.** Ketiga peran; layar kecil (paksa 360 dp lewat Developer options › Smallest width); font sistem terbesar; animasi dimatikan.
- [ ] **Step 5: Commit (oleh pengguna):** `docs: design system v3 dan audit UI`
