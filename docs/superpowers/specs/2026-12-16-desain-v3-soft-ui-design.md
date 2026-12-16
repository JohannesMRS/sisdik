# Design System v3: Soft UI Evolution

## Tujuan
Menurut pengguna, tampilan SISDIK sekarang (Design System v2, gaya "buku catatan" Swiss) terlalu sederhana: latar krem, hampir tanpa kartu, ikon polos, tanpa bayangan. Desain v3 membuat aplikasi terasa modern dan hidup, tetapi tetap resmi sebagai aplikasi jurusan. Acuannya skill **ui-ux-pro-max**.

## Keputusan pengguna (2026-12-16)
- **Gaya:** Soft UI Evolution. Di katalog skill gaya ini ditujukan untuk aplikasi enterprise/pendidikan modern: bayangan lembut berlapis, radius 8–16, animasi 200–300 ms, kontras ≥ 4.5:1, dan risiko aksesibilitas rendah.
- **Warna:** palet "university" dari skill, yaitu navy institusional dan emas.
- **Font:** sans modern.
- **Dial skill:** density 6 dan motion 4 (sedang).

## Sasaran
1. **Token baru:** warna, radius, elevasi, gerak, dan ukuran ikon. Semua pasangan teks/latar memenuhi WCAG AA.
2. **Komponen bersama** di `lib/core/widgets/` mengikuti gaya Soft UI, sehingga semua layar ikut berubah.
3. **Komponen baru:** `StatTile` dan `GradientHeader` untuk beranda.
4. **Layar prioritas dipoles:**
   - beranda ketiga peran;
   - profil;
   - kelas, tugas, presensi, dan nilai;
   - login dan Kelola admin.
5. **Dokumen:** `docs/DESIGN_SYSTEM.md` v3 dan catatan audit di `docs/UI_AUDIT.md`.

## Bukan sasaran
- Mode gelap.
- Perubahan alur, teks, rute, atau data.
- Ilustrasi besar.
- Logo atau aset resmi Polmed (tidak ada aset resmi di repo).

## Anti-sasaran
- **Logika berubah:** service, provider, route, validator, method `State`, dan percabangan render harus tetap sama. Kontrak `docs/UI_AUDIT.md` §0 tetap berlaku.
- **Gaya yang dilarang skill:** gradasi ungu/biru-ungu, glassmorphism, neumorphism yang kontrasnya rendah, dan emoji sebagai ikon.
- **Warna sebagai satu-satunya penanda status.** Status selalu berupa ikon dan teks.
- **Test lama gagal karena teks atau `Key` berubah.**

## Pendekatan yang dipertimbangkan
- **(A) Dipilih: token dan komponen dulu, lalu layar.** Satu perubahan di `lib/core/` langsung menyebar ke 40+ layar. Setelah itu layar prioritas dipoles. Risiko test kecil karena struktur widget publik tetap sama.
- (B) Tulis ulang layar satu per satu. Hasilnya lebih bebas, tetapi lama, risiko regresi tinggi, dan konsistensinya sulit dijaga.
- (C) Hanya ganti `ThemeData` (warna dan font). Paling murah, tetapi tidak mengubah kesan "polos", karena kartu, ikon, dan hierarki tetap sama.

## Desain

### Warna (`AppColors`)
Kontras dihitung dengan rumus WCAG 2.x.

| Token | Hex | Penggunaan | Kontras |
|---|---|---|---|
| `background` (alias `paper`) | `#F8FAFC` | Latar halaman | — |
| `surface` (card) | `#FFFFFF` | Kartu, sheet, input | — |
| `muted` (alias `surfaceSunken`) | `#E9EEF5` | Skeleton, segmen, area baca-saja | — |
| `foreground` (alias `ink`) | `#0F172A` | Teks utama | 17.1:1 di background, 17.9:1 di card |
| `mutedForeground` (alias `inkMuted`) | `#475569` | Teks pendukung | 7.2:1 di background, 7.6:1 di card, 6.5:1 di muted |
| `inkDisabled` | `#94A3B8` | Hanya untuk elemen nonaktif | 2.6:1 (dikecualikan) |
| `border` (alias `hairline`) | `#CBD5E1` | Garis pemisah dekoratif | 1.5:1 (dekoratif) |
| `outline` | `#64748B` | Tepi input, checkbox, tombol sekunder | 4.8:1 di card |
| `primary` (alias `navy`) | `#1E3A5F` | Tombol utama, tab aktif, header beranda | 11.5:1 di card; putih di atas primary 11.5:1 |
| `primarySoft` (alias `navySoft`) | `#E0E7F1` | Latar ikon tonal, baris terpilih | primary di atasnya 9.2:1 |
| `secondary` | `#2563EB` | Tautan, info, ikon aksen | 5.2:1 di card |
| `secondarySoft` | `#EFF6FF` | Latar ikon info | secondary 4.8:1 |
| `gold` (alias `amber`) | `#A16207` | Perhatian: deadline dekat, belum dikumpulkan, peringatan | 4.9:1 di card, 4.7:1 di background |
| `goldSoft` (alias `amberSoft`) | `#FFFBEB` | Latar ikon/baris perhatian | gold 4.8:1 |
| `success` | `#15803D` | Hasil berhasil | 5.0:1 di card |
| `successSoft` | `#F0FDF4` | Latar ikon berhasil | success 4.8:1 |
| `danger` | `#B91C1C` | Error, aksi berbahaya | 5.9:1 di dangerSoft, ≥ 6:1 di card |
| `dangerSoft` | `#FEF2F2` | Latar ikon/pesan error | — |

Catatan:
- `#DC2626` dari palet skill hanya 3.9–4.4:1 di atas latar lembut, jadi teks error memakai `#B91C1C`.
- Emas di atas `#FEF3C7` hanya 4.4:1, jadi `goldSoft` memakai `#FFFBEB`.

### Bentuk dan elevasi
- **Radius:**
  - `AppRadius.sm` 8 (chip, input kecil);
  - `md` 12 (tombol, input);
  - `lg` 16 (kartu, sheet);
  - `xl` 24 (sudut bawah header beranda).
- **Elevasi (`AppShadows`), dua tingkat bayangan lembut berlapis berwarna netral kebiruan, tanpa tepi keras:**
  - `card`: `0 1 2 rgba(15,23,42,0.04)` + `0 4 12 rgba(15,23,42,0.06)`;
  - `raised` untuk sheet dan header: `0 2 4 rgba(15,23,42,0.06)` + `0 8 24 rgba(15,23,42,0.08)`.
- Kartu tidak memakai border. Input memakai isi `muted` dengan tepi `outline` 1 px, dan saat fokus tepinya `primary` 2 px.

### Tipografi
- **Plus Jakarta Sans** (OFL, instance statis 400/500/600/700, di-bundle di `assets/fonts` bersama file lisensinya) untuk judul dan isi.
- **Atkinson Hyperlegible Mono** tetap dipakai untuk data (NIM, NIP, IPK, jam).
- **Font yang dilepas:** `CrimsonPro` dan `AtkinsonNext` dihapus dari `pubspec.yaml` dan aset kalau tidak dipakai lagi.
- **Skala:** display 28/700, title 22/700, heading 18/600, body 16/400 (tinggi baris 1.5), bodyMedium 16/500, label 14/600, caption 13/400 (minimal untuk teks pendukung), data 15 mono.
- Nama getter `AppText.*` yang sudah ada tetap dipertahankan.

### Gerak
- **Durasi:** `AppMotion.fast` 150 ms (umpan balik tekan), `base` 200 ms, `slow` 300 ms. Animasi keluar memakai sekitar 70% durasi masuk.
- **Kurva:** `Curves.easeOutCubic` saat masuk, `easeInCubic` saat keluar.
- **Stagger daftar:** 40 ms per item, maksimal 8 item yang dianimasikan, lewat `FadeSlideIn`.
- Semua animasi dimatikan bila `MediaQuery.disableAnimationsOf(context)` bernilai true.

### Ikon
- Material Icons varian *rounded*, satu gaya untuk seluruh aplikasi. Ukuran `AppIconSize.sm` 20 dan `md` 24.
- Ikon menu berada dalam **wadah tonal** bulat 40×40 (latar `*Soft`, ikon berwarna sesuai fungsi). Ini aturan v2 yang sengaja dibalik, karena Soft UI memakai warna tonal untuk mengelompokkan menu.
- Ikon dekoratif di samping teks disembunyikan dari pembaca layar (`ExcludeSemantics`).

### Komponen

| Komponen | Perubahan |
|---|---|
| `AppCard`, `ListGroup` | Kartu putih radius 16 dengan `AppShadows.card`, tanpa border; pemisah antarbaris `border` dengan inset |
| `ListRow` | Parameter publik tetap. `leading` berupa `Icon` otomatis dibungkus `TonalIcon`. Ada ripple dan tinggi minimal 56 |
| `TonalIcon` (baru) | Wadah 40×40 radius 12, `tone`: primary, secondary, gold, success, danger |
| `PrimaryButton` | Tinggi 52, radius 12, primary, state ditekan `navyPressed`, nonaktif dengan opasitas 0,38, spinner tetap |
| `SecondaryButton` | Isi `surface`, tepi `outline`, radius 12, versi destructive berwarna `danger` |
| `AppTextField` | Isi `muted`, radius 12, fokus primary 2 px, label tetap di atas |
| `SectionHeader` | Judul heading 18/600, aksi berupa teks `secondary` |
| `EmptyState` | `TonalIcon` besar 64, judul dan deskripsi di tengah |
| `SkeletonBox`, `SkeletonCard` | Shimmer lembut (statis bila reduced-motion) |
| `AppBottomNav` | `NavigationBar` dengan indikator pill `primarySoft`, ikon dan label selalu terlihat |
| `AppBottomSheet` | Radius atas 24 dan `AppShadows.raised` |
| `ProfileAvatar` | Cincin putih 3 px dan bayangan `card` |
| `StatTile` (baru) | Kartu kecil: `TonalIcon`, angka besar (data 22/700), dan label caption; ketuk opsional |
| `GradientHeader` (baru) | Latar `primary` polos (tanpa gradasi), sudut bawah radius 24, teks putih; berisi salam, nama, peran/prodi, avatar, dan tanggal |

### Layar
- **Beranda** (`home_screen.dart`, `lecturer_home_screen.dart`, `admin_home_screen.dart`, `home_info_section.dart`):
  - `GradientHeader` berisi salam "Selamat pagi/siang/sore/malam" (dari jam lokal), nama, prodi atau peran, dan avatar.
  - Di bawahnya, baris `StatTile` sesuai peran:
    - mahasiswa: IPK, SKS lulus, tugas aktif;
    - dosen: kelas aktif, kelas hari ini;
    - admin: mahasiswa aktif, dosen aktif, peringatan.
  - Angka hanya diambil dari data yang **sudah dimuat** oleh layar itu; tidak ada endpoint baru.
  - Kartu jadwal hari ini berbentuk garis waktu (jam mono di kiri, titik dan garis vertikal, MK dan ruang).
  - Kartu pengumuman (pin berupa ikon dan teks) dan kartu agenda.
- **Profil:**
  - `ProfileHeader` menjadi kartu berisi avatar 80 dengan cincin, nama, peran, dan tombol "Ganti foto";
  - `KeyValueRow` berada di dalam kartu;
  - grup menu berupa kartu dengan `TonalIcon`; "Keluar" tetap terpisah dan berwarna destructive.
- **Kelas, tugas, presensi, dan nilai:**
  - kartu kelas dengan kode MK mono dan chip rombel;
  - baris tugas dengan ikon status tonal (gold = belum, success = sudah) beserta teks.
- **Login:** latar `background`, kartu form putih, dan judul aplikasi. Ilustrasi `LoginIllustration` tetap ada karena dicari oleh test.
- **Kelola admin:** `_tile` memakai `TonalIcon` dengan tone per kategori:
  - akademik: primary;
  - akun: secondary;
  - keamanan: gold.

### Font
File diambil dari repositori resmi `google/fonts` (OFL) dan disalin ke `mobile_app/assets/fonts/` beserta file lisensinya. Tidak ada `google_fonts` atau unduhan saat runtime.

## Pembagian kerja (perkiraan task)
1. Token, font, dan `ThemeData` (`app_theme.dart`, `pubspec.yaml`, aset font).
2. Komponen bersama dan komponen baru (`TonalIcon`, `StatTile`, `GradientHeader`).
3. Beranda ketiga peran.
4. Profil, kelas, tugas, presensi, dan nilai (mahasiswa dan dosen).
5. Login, Kelola admin, dan layar admin lainnya.
6. `DESIGN_SYSTEM.md` v3, `UI_AUDIT.md`, dan skenario uji visual di HP.

## Batasan
- Dikerjakan di branch `design` (sudah dibuat pengguna). Setiap task berhenti untuk di-commit pengguna, tanpa auto-commit.
- Jangan `dart format` file lama.
- `flutter analyze` harus bersih dan `flutter test` harus 147/147. Teks, `Key`, dan tipe widget yang dicari test tidak boleh berubah. Penyesuaian test yang murni karena tata letak (mis. perlu menggulir) dicatat.
- Backend tidak berubah.

## Keputusan yang saya ambil (silakan koreksi)
- Warna merah untuk teks memakai `#B91C1C`, bukan `#DC2626` dari skill, karena yang terakhir gagal AA di atas latar lembut.
- `goldSoft` memakai `#FFFBEB`, bukan kuning muda yang lebih pekat, demi kontras.
- Header beranda memakai navy **polos**, bukan gradasi. Namanya tetap `GradientHeader` agar mudah dikenali; boleh diganti `HomeHeader`.
- Ikon tetap Material Icons *rounded* (sudah tersedia tanpa dependensi baru), bukan Phosphor/Lucide seperti saran skill untuk web.
- Atkinson Hyperlegible Mono tetap dipakai untuk data, karena angka tabularnya sudah teruji dan pasangan mono ini tidak dicakup oleh saran skill.
- Statistik beranda hanya memakai data yang sudah ada di respons. Kalau sebuah angka tidak tersedia di layar itu, ubinnya tidak ditampilkan.
