# SISDIK — Design System v3: Soft UI Evolution

Status: **diterapkan (2026-12-16)** di branch `design`, menggantikan v2 (lihat §10 Riwayat).
- Spec: `docs/superpowers/specs/2026-12-16-desain-v3-soft-ui-design.md`.
- Token: `mobile_app/lib/core/theme/app_theme.dart`.
- Komponen: `mobile_app/lib/core/widgets/`.

Disusun dengan skill `ui-ux-pro-max`. Pilihan pengguna:
- **Gaya:** Soft UI Evolution.
- **Palet:** "university" (navy institusional dan emas).
- **Font:** sans modern (Plus Jakarta Sans).
- **Dial:** density 6, motion 4.

---

## 1. Arah

Modern, hidup, tetap resmi. Kartu putih dengan bayangan lembut di atas latar abu kebiruan, ikon dalam wadah tonal per kategori, dan kepala beranda navy.

Prinsip:
1. **Warna punya fungsi:**
   - navy: navigasi dan aksi utama;
   - biru: info dan berkas;
   - emas: perhatian dan keamanan;
   - hijau: hasil, pengesahan, dan konten;
   - merah: error dan aksi berbahaya.
2. **Status tidak pernah hanya lewat warna.** Selalu ada ikon dan teks.
3. **Data dibaca sebagai data.** NIM, NIP, IPK, jam, dan angka ringkasan memakai font mono dengan angka tabular.
4. **Hanya tampilan yang berubah.** Teks, `Key`, rute, service, dan logika `State` mengikuti kontrak di `UI_AUDIT.md` §0.

## 2. Warna (`AppColors`)

Kontras dihitung dengan rumus WCAG dan divalidasi oleh `test/theme_tokens_test.dart`. Syaratnya: teks ≥ 4.5:1, elemen non-teks ≥ 3:1.

| Token (alias v2) | Hex | Penggunaan | Kontras |
|---|---|---|---|
| `background` (`paper`) | `#F8FAFC` | Latar halaman | — |
| `surface` | `#FFFFFF` | Kartu, sheet, input | — |
| `muted` (`surfaceSunken`) | `#E9EEF5` | Isi input, skeleton | — |
| `foreground` (`ink`) | `#0F172A` | Teks utama | 17.1:1 di background |
| `mutedForeground` (`inkMuted`) | `#475569` | Teks pendukung | 7.2:1 di background, 6.5:1 di muted |
| `inkDisabled` | `#94A3B8` | Elemen nonaktif saja | 2.6:1 (dikecualikan WCAG) |
| `border` (`hairline`) | `#CBD5E1` | Garis pemisah dekoratif | 1.5:1 (dekoratif) |
| `outline` | `#64748B` | Tepi input, tombol sekunder | 4.8:1 di surface |
| `primary` (`navy`) | `#1E3A5F` | Tombol utama, tab aktif, header beranda | 11.5:1; putih di atasnya 11.5:1 |
| `primaryPressed` (`navyPressed`) | `#152B47` | State tombol ditekan | — |
| `primarySoft` (`navySoft`) | `#E0E7F1` | Latar ikon tonal, indikator tab | primary di atasnya 9.2:1 |
| `secondary` | `#2563EB` | Tautan, ikon info/berkas | 5.2:1 di surface |
| `secondarySoft` | `#EFF6FF` | Latar ikon info | secondary 4.8:1 |
| `gold` (`amber`) | `#A16207` | Deadline dekat, peringatan, keamanan | 4.9:1 di surface |
| `goldSoft` (`amberSoft`) | `#FFFBEB` | Latar ikon dan kolom tanggal mendesak | gold 4.75:1 |
| `success` | `#15803D` | Hasil berhasil | 5.0:1 di surface |
| `successSoft` | `#F0FDF4` | Latar ikon berhasil | success 4.8:1 |
| `danger` | `#B91C1C` | Error, aksi berbahaya | 5.9:1 di dangerSoft |
| `dangerSoft` | `#FEF2F2` | Latar ikon/pesan error | — |

## 3. Bentuk, elevasi, gerak, ikon

**Radius (`AppRadius`):**
- `sm` 8: chip.
- `md` 12: tombol, input, kolom tanggal.
- `lg` 16: kartu, `StatTile`.
- `xl` 24: sudut bawah header beranda, bottom sheet, kartu login.

**Elevasi (`AppShadows`).** Dua tingkat bayangan berlapis berwarna `#0F172A` dengan alpha rendah:
- `card`: `0 1 2 / 4%` + `0 4 12 / 6%`.
- `raised` (sheet, nav bawah, kartu login): `0 2 4 / 6%` + `0 8 24 / 8%`.

Kartu tidak memakai border.

**Gerak (`AppMotion`):**
- **Durasi:** `fast` 150 ms (umpan balik tekan), `base` 200 ms, `slow` 300 ms. Animasi keluar sekitar 70% dari durasi masuk.
- **Stagger daftar:** 40 ms per item, maksimal 8 item (`staggerDelay`).
- **Reduced motion:** `FadeSlideIn` dan shimmer diam bila `MediaQuery.disableAnimations` aktif.

**Ikon:**
- Material Icons varian *rounded*. Ukuran `AppIconSize.sm` 20 dan `md` 24.
- Ikon menu berada dalam `TonalIcon` 40×40 (radius 30% dari ukuran, ikon 50% dari ukuran). Aturan v2 "tanpa ikon berwarna" sengaja dibalik.
- Ikon dekoratif dibungkus `ExcludeSemantics`.

## 4. Tipografi

- **Plus Jakarta Sans** (OFL, statis 400/500/600/700, di `assets/fonts` bersama `OFL-PlusJakartaSans.txt`).
- **Atkinson Hyperlegible Mono** untuk data.
- **Skala:** display 28/700, title 22/700, heading 18/600, body 16/400 (tinggi baris 1.5), bodyMedium 16/500, label 14/600, caption 13/400, data 15 mono, `statValue` 22/500 mono.
- Teks pendukung minimal 13. Semua teks ikut skala font sistem.

## 5. Komponen

| Komponen | Gaya v3 |
|---|---|
| `AppCard`, `ListGroup` | Kartu putih radius 16, `AppShadows.card`, tanpa border. Antarbaris dipisah `Divider` |
| `ListRow` | `leading: Icon` otomatis menjadi `TonalIcon` (`leadingTone`, default primary). Tinggi baris 56, ripple `primarySoft`, chevron bila bisa ditekan |
| `TonalIcon` | `Tone.primary/secondary/gold/success/danger` → latar `*Soft`, ikon berwarna |
| `StatTile` | Kartu kecil berisi `TonalIcon` 32, angka `statValue` (`FittedBox`), dan label caption. Pembaca layar membacanya sebagai "label nilai" |
| `StatTileGrid` | 2–3 ubin per baris dengan tinggi seragam. Ubin tanpa data tidak ditampilkan (`studentStats`, `lecturerStats`, `adminStats`) |
| `GradientHeader` | Latar `primary` **polos** (nama dipertahankan), sudut bawah 24. Berisi salam (`greetingFor`), nama (header semantics), avatar, dan baris `StatTile` |
| `PrimaryButton` / `SecondaryButton` | Tinggi 52, radius 12, nonaktif dengan opasitas 0.38. Sekunder berisi `surface` dengan tepi `outline`; versi destructive merah |
| `AppTextField` | Isi `muted`, fokus `primary` 2 px, label tetap terlihat |
| `EmptyState` | `TonalIcon` 64, judul, dan deskripsi |
| `SkeletonCard` | Kartu berbayang dengan shimmer, diam saat reduced motion |
| `ProfileAvatar` | Cincin putih (3 px bila ≥ 56, selain itu 2 px) dengan bayangan `card` |
| `ProfileHeader` | Kartu putih: avatar 80, nama `title`, peran, dan "Ganti foto" |
| `ProfileMenuTile` | Parameter `tone`; `destructive` → danger |
| `AssignmentRow` | Kolom tanggal 52 px: `goldSoft` bila mendesak, selain itu `primarySoft` |
| `AppBottomNav` | Indikator pill `primarySoft`, label selalu tampil, bayangan ke atas |
| `AppBottomSheet` | Radius atas 24 |

**Pemetaan tone:**
- Akademik dan Transkrip: secondary.
- Keamanan (Ganti Password, Aktivitas akun, riwayat password, Peringatan Keamanan): gold.
- Berkas dan lampiran: secondary.
- Pengesahan, nilai, Import Nilai, dan Pengumuman: success.
- Menu Kelola admin:
  - data master (Mahasiswa, Rombel, Dosen, Prodi, Mata Kuliah, Periode, Kalender): primary;
  - Admin Prodi dan Jabatan Dosen: secondary.
- Jadwal hari ini: secondary. Agenda: gold.

## 6. Layar

- **Beranda (tiga peran):**
  - Header navy dengan salam, nama, avatar, dan ubin ringkasan:
    - mahasiswa: IPK, SKS lulus, Tugas aktif;
    - dosen: Kelas diampu, Tugas dibuat;
    - admin: 2×2 Mahasiswa, Dosen, Prodi, Mata kuliah di badan halaman.
  - Kartu identitas: NIM dan prodi untuk mahasiswa, NIP untuk dosen.
  - Bagian jadwal, pengumuman, dan agenda dengan ikon tonal.
- **Profil:** `ProfileHeader` berupa kartu, grup menu dengan tone per kategori.
- **Login:** ilustrasi, wordmark navy, dan form dalam kartu radius 24 `raised`.
- **Kelola admin:** ikon tonal per kategori (§5).

## 7. Larangan

- Emoji sebagai ikon.
- Gradasi (termasuk ungu atau biru-ungu).
- Glassmorphism dan blur dekoratif.
- Informasi yang hanya disampaikan lewat warna.
- Teks di bawah 13.
- Warna hex mentah di layar (wajib lewat `AppColors`).
- Animasi yang mengabaikan reduced motion.
- Badge kecil berwarna sebagai satu-satunya penanda status.

## 8. Penyimpangan dari saran skill

| Saran skill | Keputusan | Alasan |
|---|---|---|
| Destructive `#DC2626` | `#B91C1C` | `#DC2626` hanya 3.9–4.4:1 di latar lembut |
| Kuning lembut `#FEF3C7` | `goldSoft` `#FFFBEB` | Emas di atas `#FEF3C7` hanya 4.4:1 |
| Ikon Phosphor/Lucide | Material Icons rounded | Sudah tersedia di Flutter tanpa dependensi baru, satu gaya konsisten |
| Satu font untuk semua | Mono Atkinson tetap untuk data | Angka tabular sudah teruji (v2) |
| Header gradasi | Navy polos | Larangan gradasi tetap berlaku; nama `GradientHeader` dipertahankan |
| Jadwal berupa garis waktu | Daftar dengan ikon tonal | Teks baris jadwal dikunci test; kolom jam terpisah akan menggandakan jam |
| Ubin dosen "Hari ini" | "Tugas dibuat" | Jumlah jadwal hari ini dimuat terpisah; tanpa panggilan service baru |

## 9. Verifikasi

- `flutter analyze` bersih dan `flutter test` 167/167 (2026-12-16). Test v3:
  - `theme_tokens_test`: kontras, alias, font, radius, gerak.
  - `design_v3_widgets_test`: TonalIcon, ListRow tonal, StatTile, GradientHeader, stagger, skeleton reduced motion, tombol ≥ 52, EmptyState, ProfileHeader, ProfileMenuTile.
  - `home_design_test`: ringkasan beranda, grid 360 dp dengan teks 1.3×.
  - `admin_scope_test`: tone menu Kelola.
- Tidak ada test lama yang diubah selain test token v2 di `core_widgets_test` (diperbarui ke nilai v3).
- Uji di HP: lihat `UI_AUDIT.md` §9.

## 10. Riwayat

- **v1 Academic Blue (2026-12-02):** palet Tailwind blue/slate, kartu di semua tempat. Diganti karena terlihat generik dan kontras status gagal.
- **v2 "Buku catatan akademik" (2026-12-02):**
  - palet paper/ink/navy/amber, font Crimson Pro + Atkinson Hyperlegible Next/Mono;
  - tanpa bayangan dan tanpa ikon berwarna;
  - komponen `ListGroup`/`ListRow`, `KeyValue`, `AssignmentRow`.
  - Diganti oleh v3 karena terasa terlalu sederhana menurut pengguna.
  - Komponen dan alias tokennya dipertahankan. Dokumen lengkap v2 ada di riwayat git berkas ini.
