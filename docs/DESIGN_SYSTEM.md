# SISDIK — Design System v2

Status: **diterapkan (2026-12-02)** di seluruh layar mahasiswa, dosen, auth, dan admin. Dokumen ini menggantikan `docs/phases/design.md` (Academic Blue). Token: `mobile_app/lib/core/theme/app_theme.dart`; komponen: `mobile_app/lib/core/widgets/`. Penyimpangan dari rencana tercatat di §14.
Disusun dengan skill `ui-ux-pro-max` (design system: *Minimalism & Swiss Style*, profil warna *scholarly navy + citation gold*, pasangan font *academic/research*) lalu disesuaikan dengan aturan proyek: light mode saja, tanpa badge, status berupa ikon + teks, dan font di-bundle lokal (OFL).

---

## 1. Diagnosis tampilan lama

Tampilan sekarang sudah rapi, tetapi terlihat seperti template generik. Penyebabnya:

| Masalah | Bukti di kode | Dampak |
|---|---|---|
| Palet bawaan Tailwind (`blue-600` + `slate-*`) | `AppColors` di [app_theme.dart](../mobile_app/lib/core/theme/app_theme.dart) | Kombinasi warna yang paling umum dipakai template dan aplikasi buatan AI; tidak ada identitas. |
| Setiap informasi dibungkus kartu (border + shadow + radius 16) | `AppCard` dipakai untuk info profil, menu, riwayat, setiap tugas, setiap menu admin | Layar terasa seperti tumpukan kotak; hierarki datar karena semuanya sama penting. |
| Ikon di dalam kotak/lingkaran biru muda | `InfoTile`, `ProfileMenuTile`, `AdminIconBox`, `EmptyState` | Pola khas dashboard "AI slop"; ikon dekoratif menyaingi teks. |
| **Kontras status gagal WCAG** | Warning `#F59E0B` di atas putih = **2.15:1**, Success `#16A34A` = **3.30:1**, keduanya dipakai sebagai teks 12px di `StatusText` | Status tugas ("Belum dikumpulkan", "Sudah dikumpulkan") sulit dibaca. Wajib diperbaiki. |
| Teks isi 14px, pendukung 12px | `AppText.body` / `AppText.support` | Di bawah anjuran 16px untuk teks isi di mobile. |
| Dua font sans yang mirip (Manrope + IBM Plex Sans) | `AppText` | Perbedaannya tidak terlihat, jadi tidak menambah hierarki. |

## 2. Arah desain

**"Buku catatan akademik"**: kertas hangat, tinta navy, satu aksen amber seperti stabilo. Struktur ala Swiss: grid tegas, tipografi sebagai pembentuk hierarki, dekorasi minimal.

Prinsip:
1. **Tipografi dulu, kotak belakangan.** Hierarki dibentuk dari ukuran, ketebalan, dan jarak, bukan dari kartu dan ikon.
2. **Satu permukaan per kelompok.** Item yang sejenis berada dalam satu grup dengan garis pemisah tipis, bukan satu kartu per item.
3. **Warna punya fungsi.** Navy = bisa ditekan/aktif. Amber = butuh perhatian (deadline dekat, belum dikumpulkan). Hijau/merah = hasil. Selain itu netral.
4. **Data akademik dibaca sebagai data.** NIM, NIP, kode MK, IPK, dan jam memakai font mono dengan angka tabular.

Dilarang: gradasi (termasuk ungu/biru-ungu), glassmorphism, shadow pada kartu, ikon di dalam kotak/lingkaran berwarna, emoji sebagai ikon, ilustrasi besar dekoratif, statistik yang tidak dibutuhkan pengguna.

## 3. Palet warna

Semua pasangan teks/latar sudah dihitung rasionya (WCAG 2.2 AA: teks ≥ 4.5:1, elemen non-teks ≥ 3:1).

### Netral (≈ 90% layar)

| Token | Hex | Penggunaan | Kontras |
|---|---|---|---|
| `paper` | `#F6F5F1` | Latar halaman (putih hangat, bukan slate dingin) | — |
| `surface` | `#FFFFFF` | Grup list, input, sheet, dialog | — |
| `surfaceSunken` | `#EFEDE8` | Skeleton, latar segmen, area baca-saja | — |
| `ink` | `#1B1F24` | Teks utama, judul | 15.2:1 di `paper` |
| `inkMuted` | `#565B63` | Teks pendukung, label, placeholder | 6.3:1 di `paper`, 6.8:1 di `surface` |
| `inkDisabled` | `#868B92` | **Hanya** untuk elemen nonaktif (dikecualikan dari aturan kontras) | 3.4:1 |
| `hairline` | `#DEDBD3` | Garis pemisah list dan tepi grup (dekoratif) | — |
| `outline` | `#8C8F94` | Tepi input, tombol sekunder, checkbox (wajib terlihat) | 3.2:1 di `surface` |

### Merek dan aksen (≈ 10%)

| Token | Hex | Penggunaan | Kontras |
|---|---|---|---|
| `navy` | `#1E3A5F` | Tombol utama, link, tab aktif, focus ring | 11.5:1 di `surface`; putih di atas navy 11.5:1 |
| `navyPressed` | `#152B47` | State ditekan tombol utama | — |
| `navySoft` | `#E4EAF1` | Latar baris terpilih, pesan info | navy di atasnya 9.5:1 |
| `amber` | `#B45309` | Aksen perhatian: deadline < 24 jam, status belum dikumpulkan | 5.0:1 di `surface`, 4.6:1 di `paper` |
| `amberSoft` | `#FBF1E4` | Latar baris yang perlu perhatian (opsional, hemat) | — |

### Semantik

| Token | Hex | Pengganti | Kontras |
|---|---|---|---|
| `success` | `#15803D` | `#16A34A` (3.3:1, gagal) | 5.0:1 |
| `warning` | `#B45309` (= `amber`) | `#F59E0B` (2.15:1, gagal) | 5.0:1 |
| `danger` | `#B42318` | `#DC2626` | 6.6:1 |

Aturan: warna semantik selalu disertai ikon + teks (tetap tanpa badge). Jangan memakai `amber` untuk dekorasi; ia hanya muncul bila ada yang perlu ditindaklanjuti, sehingga tetap bermakna.

## 4. Tipografi

Rekomendasi skill: **Crimson Pro** (judul) + **Atkinson Hyperlegible** (isi), profil *academic, scholarly, accessible*. Disesuaikan untuk aplikasi mobile:

| Peran | Font | Alasan |
|---|---|---|
| Display / judul halaman | **Crimson Pro** 600 | Serif bernuansa akademik; langsung membedakan SISDIK dari aplikasi sans generik. Dipakai hanya pada ukuran ≥ 22px. |
| UI dan isi | **Atkinson Hyperlegible Next** 400/500/600/700 | Dirancang untuk keterbacaan maksimal; versi *Next* punya bobot lengkap (versi lama hanya 400/700). |
| Data | **Atkinson Hyperlegible Mono** 400/500 | NIM, NIP, kode MK, IPK, jam, ukuran file. `0/O` dan `1/l/I` jelas berbeda, angka rata lebar. |

Ketiganya berlisensi OFL dan tersedia di Google Fonts. Font di-bundle di `assets/fonts/`, menggantikan Manrope dan IBM Plex Sans.

### Skala (basis 16, rasio ≈ 1.2)

| Token | Font | Ukuran / tinggi baris | Bobot | Contoh pemakaian |
|---|---|---|---|---|
| `display` | Crimson Pro | 28 / 34 | 600 | Sapaan + nama di Home, nama di Profil, "SISDIK" di Login |
| `title` | Crimson Pro | 22 / 28 | 600 | Judul AppBar halaman detail |
| `heading` | Atkinson Next | 18 / 24 | 700 | Judul bagian ("Tugas terbaru", "Jadwal") |
| `bodyStrong` | Atkinson Next | 16 / 24 | 600 | Judul tugas, nama MK di list |
| `body` | Atkinson Next | 16 / 24 | 400 | Teks isi, deskripsi, input |
| `label` | Atkinson Next | 14 / 20 | 500 | Label field, tombol teks, meta |
| `caption` | Atkinson Next | 13 / 18 | 400 | Keterangan tambahan, label tab bawah |
| `overline` | Atkinson Next | 12 / 16, huruf kapital, spasi +0.6 | 600 | Label kelompok ("SEMESTER 3", "KEAMANAN") |
| `data` | Atkinson Mono | 15 / 22 | 500 | NIM, kode MK, IPK, jam |
| `dataLarge` | Atkinson Mono | 28 / 32 | 500 | Angka ringkasan admin, IPK di Profil |

Aturan: tidak ada teks isi di bawah 13px. Judul satu baris, gunakan `maxLines` + ellipsis hanya untuk nama di header. Teks harus tetap rapi saat skala teks sistem 130%.

## 5. Spacing, radius, garis, elevasi

**Spacing (kelipatan 4):** `4 · 8 · 12 · 16 · 20 · 24 · 32 · 48`

| Konteks | Nilai |
|---|---|
| Gutter halaman (kiri-kanan) | 20 |
| Jarak antarbagian | 32 |
| Judul bagian → isi | 12 |
| Padding baris list | vertikal 14, horizontal 16 (tinggi minimum 56) |
| Label field → input | 8 |
| Antar-field form | 20 |
| Target sentuh minimum | 48 × 48 |

**Radius:** lebih kecil dan tegas daripada sebelumnya (16 → 12, 12 → 8).

| Token | Nilai | Untuk |
|---|---|---|
| `radiusSm` | 6 | Skeleton, chip filter |
| `radiusMd` | 8 | Tombol, input |
| `radiusLg` | 12 | Grup list, dialog, bottom sheet (sudut atas) |
| `radiusFull` | 999 | Avatar saja |

**Garis dan elevasi:**
- Tanpa shadow pada kartu/grup. Pemisah cukup dengan `hairline` 1px.
- Shadow hanya untuk lapisan melayang: bottom sheet, dialog, snackbar (`0 8 24 rgba(27,31,36,0.12)`).
- Focus ring: 2px `navy` dengan offset 2px.

## 6. Gaya komponen

### 6.1 Tombol
| Varian | Gaya | Pemakaian |
|---|---|---|
| Primary | Isi `navy`, teks putih `label` 600, tinggi 48, radius 8. Ditekan: `navyPressed` + skala 0.98 (100ms). Loading: spinner 18px, lebar tetap. | **Satu per layar** (Masuk, Kirim, Simpan) |
| Secondary | Latar transparan, garis 1px `outline`, teks `ink`. | Aksi pendamping (Pilih File, Coba lagi) |
| Text | Teks `navy` 500, tanpa latar, tinggi minimum 48. | Lupa password?, Lihat semua |
| Destructive | Varian Secondary dengan teks dan garis `danger`; primary-danger hanya di dialog konfirmasi. | Keluar, Hapus tugas |
| Disabled | Opasitas 0.4 + atribut nonaktif; tidak berubah warna. | — |

### 6.2 Input
- Label `label` di atas field (bukan placeholder sebagai label).
- Field: latar `surface`, garis 1px `outline`, radius 8, tinggi 52, teks `body` 16.
- Fokus: garis 2px `navy`. Error: garis 2px `danger` + pesan di bawah field dengan ikon dan teks.
- Ikon prefix dihapus (NIM, gembok); cukup label. Ikon suffix hanya untuk aksi (tampilkan password).
- Field NIM/NIP memakai font `data`.

### 6.3 List group (pengganti `AppCard` per item)
- Satu `surface` dengan radius 12 dan garis `hairline`, berisi baris-baris yang dipisah garis inset 16px.
- Satu grup per kelompok makna (mis. semua tugas terbaru dalam satu grup, bukan tiga kartu).
- Baris: tinggi minimum 56, chevron `inkMuted` di kanan bila bisa ditekan, umpan balik tekan berupa latar `surfaceSunken`.
- Label grup memakai `overline` di atas grup, di luar permukaan.

### 6.4 Baris tugas (Home, Detail MK)
```
┌──────────────────────────────────────────────┐
│  12    IF301 · Pemrograman Mobile            │
│  DES   Laporan UTS Flutter              ›    │
│  23:59 ● Belum dikumpulkan · sisa 6 jam      │
├──────────────────────────────────────────────┤
│  15    IF305 · Basis Data                    │
│  DES   Normalisasi ERD                  ›    │
│  08:00 ✓ Sudah dikumpulkan                   │
└──────────────────────────────────────────────┘
```
- Kolom kiri (lebar 48): tanggal deadline; tanggal `dataLarge` 22, bulan `overline`, jam `caption` mono. Kolom ini membuat daftar mudah dipindai berdasarkan waktu.
- Baris 1: kode MK (mono) · nama MK, `caption` `inkMuted`.
- Baris 2: judul tugas, `bodyStrong`.
- Baris 3: status (ikon + teks). Bila deadline < 24 jam dan belum dikumpulkan, tanggal di kolom kiri berwarna `amber`.
- Deskripsi tugas tidak ditampilkan di list (cukup di detail) agar list tetap padat dan bersih.

### 6.5 Pasangan label–nilai (pengganti `InfoTile`)
- Tanpa ikon. Label `caption` `inkMuted` di atas, nilai di bawah (`data` untuk NIM/IPK, `body` untuk teks).
- Di Home: tiga nilai dalam satu baris tanpa kartu, dipisah garis vertikal `hairline`:
  `NIM 2205181001 │ Prodi TRPL │ IPK 3.62`

### 6.6 Angka ringkasan (Admin Home)
- Grid 2 × 2 tanpa kartu dan tanpa ikon: angka `dataLarge` + label `caption`, dipisah garis `hairline`.
- "Aksi cepat" menjadi satu list group berisi tiga baris. Jumlah reset yang menunggu ditulis sebagai teks `amber` ("3 menunggu"), bukan badge.

### 6.7 Status
- Pertahankan `StatusText` (ikon 16 + teks `caption` 500) dengan warna baru: `success` / `amber` / `danger`.
- Ikon dari keluarga yang sama (Material Symbols Rounded, *outlined*, bobot 400). Jangan mencampur ikon *filled* dan *outlined* di level yang sama.

### 6.8 AppBar dan header halaman
- Halaman utama (Home, Courses, Profil): tanpa AppBar berwarna. Judul besar `display` di dalam konten, tergulir bersama konten.
- Halaman detail: AppBar latar `paper`, judul `title`, tombol kembali 48×48. Garis `hairline` muncul hanya saat konten tergulir.

### 6.9 Navigasi bawah
- Latar `surface`, garis atas `hairline`, tinggi 64.
- Hilangkan indikator pil biru muda (ciri khas Material 3 default). Tab aktif: ikon *filled* + label 600 `navy`. Tab tidak aktif: ikon *outlined* + label `inkMuted`.
- Tetap 3 tab: Home · Courses · Profile (admin: Home · Kelola · Profil).

### 6.10 Profil
- Header: avatar 80 rata kiri, nama `display`, peran + NIM (`data`) di bawahnya. Tombol "Ganti foto" menjadi tombol teks; hapus tombol kamera bulat yang menempel di avatar.
- Pengaturan dikelompokkan: `KEAMANAN` (Ganti Password, Biometric, Wajah) sebagai satu list group, `RIWAYAT PASSWORD` sebagai list group kedua.
- Tombol Keluar: Destructive secondary, terpisah 32px dari grup terakhir.

### 6.11 Dialog, bottom sheet, snackbar
- Dialog: radius 12, judul `heading`, isi `body`, aksi rata kanan (Text + Primary/Danger).
- Bottom sheet: radius atas 12, drag handle 32×4 `hairline`.
- Snackbar: latar `ink`, teks putih, radius 8, muncul 4 detik, tidak mengambil fokus.

### 6.12 Loading, empty, error
- Skeleton: blok `surfaceSunken` dengan bentuk sama persis dengan baris aslinya (kolom tanggal + 3 baris teks). Shimmer pelan (1.2 s) dan mati saat *reduce motion*.
- Empty: ikon outline 32px `inkMuted` tanpa lingkaran latar, judul `bodyStrong`, deskripsi `body` `inkMuted`, rata tengah, maksimal lebar 280.
- Error: susunan sama, ikon `danger`, tombol Secondary "Coba lagi".

## 7. Ikon
- Satu keluarga: **Material Symbols Rounded** (sudah sesuai `design.md` lama), varian *outlined* untuk umum, *filled* hanya untuk tab aktif dan status selesai.
- Ukuran token: `16` (inline status/meta), `20` (baris list, tombol), `24` (AppBar, tab).
- Ikon dekoratif di samping teks diberi `excludeSemantics`; tombol ikon wajib punya `tooltip`/label semantik.

## 8. Gerak (motion)
| Token | Durasi | Kurva | Pemakaian |
|---|---|---|---|
| `fast` | 100ms | `easeOut` | Tekan tombol, umpan balik baris |
| `base` | 200ms | `easeOutCubic` | Perubahan state, crossfade konten |
| `page` | 280ms masuk / 200ms keluar | `easeOutCubic` / `easeIn` | Transisi halaman (geser 16px + fade) |

- Muncul bertahap (`FadeSlideIn`) hanya untuk isi list pertama kali dimuat: offset 8px, jeda 40ms per item, maksimal 5 item.
- Semua animasi dinonaktifkan bila `MediaQuery.disableAnimations` aktif.
- Ilustrasi login tetap (sudah disetujui 2026-12-02), tetapi warnanya diselaraskan ke `navy` + `amber` dan ukurannya dibatasi tinggi 120.

## 9. Token Flutter (rancangan)

```dart
class AppColors {
  static const paper = Color(0xFFF6F5F1);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSunken = Color(0xFFEFEDE8);
  static const ink = Color(0xFF1B1F24);
  static const inkMuted = Color(0xFF565B63);
  static const inkDisabled = Color(0xFF868B92);
  static const hairline = Color(0xFFDEDBD3);
  static const outline = Color(0xFF8C8F94);
  static const navy = Color(0xFF1E3A5F);
  static const navyPressed = Color(0xFF152B47);
  static const navySoft = Color(0xFFE4EAF1);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFBF1E4);
  static const success = Color(0xFF15803D);
  static const danger = Color(0xFFB42318);
}

class AppSpacing { // kelipatan 4
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0,
      s20 = 20.0, s24 = 24.0, s32 = 32.0, s48 = 48.0;
  static const gutter = s20;
  static const section = s32;
}

class AppRadius { static const sm = 6.0, md = 8.0, lg = 12.0; }

class AppFonts {
  static const display = 'CrimsonPro';
  static const ui = 'AtkinsonNext';
  static const mono = 'AtkinsonMono';
}
```
Komponen membaca warna dan teks dari `Theme.of(context)` (`ColorScheme` + `TextTheme`) agar tidak ada hex mentah di layar. Pemetaan `ColorScheme`: `primary = navy`, `onPrimary = white`, `secondary = amber`, `surface = surface`, `onSurface = ink`, `onSurfaceVariant = inkMuted`, `outline = outline`, `outlineVariant = hairline`, `error = danger`, `scaffoldBackgroundColor = paper`.

Font yang perlu di-bundle:
```
assets/fonts/CrimsonPro-SemiBold.ttf                 (600)
assets/fonts/AtkinsonHyperlegibleNext-Regular.ttf    (400)
assets/fonts/AtkinsonHyperlegibleNext-Medium.ttf     (500)
assets/fonts/AtkinsonHyperlegibleNext-SemiBold.ttf   (600)
assets/fonts/AtkinsonHyperlegibleNext-Bold.ttf       (700)
assets/fonts/AtkinsonHyperlegibleMono-Regular.ttf    (400)
assets/fonts/AtkinsonHyperlegibleMono-Medium.ttf     (500)
```

## 10. Pemetaan dari tampilan lama

| Lama | Baru |
|---|---|
| `AppCard` dengan shadow untuk setiap item | `ListGroup` + `ListRow` (satu permukaan per kelompok, tanpa shadow) |
| `InfoTile` dengan ikon dalam kotak biru | `KeyValue` tanpa ikon, nilai dalam font mono |
| `AdminMenuCard` + `AdminIconBox` | `ListRow` dengan ikon 20 polos di dalam satu `ListGroup` |
| `ProfileMenuTile` dengan kotak ikon | `ListRow` (ikon polos `inkMuted`) |
| `EmptyState` / `ErrorState` dengan lingkaran berwarna | Ikon outline polos 32px |
| `_AssignmentCard` (kartu + deskripsi 2 baris) | `AssignmentRow` dengan kolom tanggal |
| Indikator pil di `AppBottomNav` | Ikon filled/outlined + warna label |
| `subtleShadow` | Dihapus (hanya untuk lapisan melayang) |
| Manrope + IBM Plex Sans | Crimson Pro + Atkinson Hyperlegible Next + Mono |
| `#2563EB` / slate | `navy` / netral hangat |

## 11. Urutan implementasi yang diusulkan

1. **Token dan tema**: ganti `app_theme.dart`, tambahkan font, pertahankan alias lama sementara agar layar belum rombak tetap jalan.
2. **Komponen inti** di `lib/core/widgets/`: `ListGroup`, `ListRow`, `KeyValue`, `AssignmentRow`, serta perbarui tombol, input, `StatusText`, empty/error, skeleton, bottom nav.
3. **Layar mahasiswa** (S1–S5), lalu **dosen** (L1–L5), lalu **admin**, lalu **auth**.
4. Hapus alias lama dan `AppCard` setelah tidak ada pemakai.
5. Perbarui widget test yang mencari teks/ikon tertentu, lalu uji manual di layar 360px dan skala teks 130%.

## 12. Dokumen yang ikut diperbarui (selesai 2026-12-02)
- `docs/context.md`: bagian warna dan font (baris 85–86).
- `docs/phases/design.md`: tandai digantikan oleh dokumen ini.
- `docs/ui-screens.md`: aturan bersama "Background `#F8FAFC` … accent `#2563EB`" diganti token baru. Urutan komponen tiap layar **tidak berubah**; yang berubah hanya gaya visual.

## 13. Checklist sebelum serah terima
- [ ] Semua teks ≥ 4.5:1 terhadap latarnya; tepi input dan ikon bermakna ≥ 3:1.
- [ ] Status selalu ikon + teks; tidak ada badge.
- [ ] Tidak ada gradasi, shadow kartu, atau ikon dalam kotak berwarna.
- [ ] Satu tombol Primary per layar.
- [ ] Target sentuh ≥ 48 × 48; jarak antartarget ≥ 8.
- [ ] Skeleton, empty, dan error tersedia untuk setiap data API.
- [ ] Rapi pada lebar 360px dan skala teks 130%; tidak ada scroll horizontal.
- [ ] Animasi mati saat *reduce motion*.
- [ ] Tidak ada hex mentah di file layar; semua lewat token/tema.

## 14. Catatan implementasi (penyimpangan dari rencana)
- **Token tambahan:** `AppText.dataCaption` (mono 13 sekunder) untuk kode MK, SKS, ukuran file, dan waktu di baris meta. Baris meta yang panjang (mis. `NIM · tanggal jam`) memakai `caption` dengan angka tabular agar tidak terpotong.
- **Label grup** memakai `heading`/`label` tanpa huruf kapital, karena teks seperti `Keamanan` dan `Semester N` harus tetap sama (dirujuk test dan `ui-screens.md`). Gaya `overline` hanya dipakai untuk bulan di kolom tanggal.
- **`AssignmentRow.showTime`:** Detail MK mahasiswa (S3) menampilkan tanggal deadline tanpa jam, mengikuti tampilan lama.
- **`Umum` / `Prodi lain`** di Atur Mata Kuliah tetap teks terpisah setelah pemisah ` · ` (bukan digabung ke baris meta) agar dapat dirujuk sendiri.
- **Kepala detail admin** (mahasiswa, dosen, MK) memakai judul + satu baris meta dengan teks lama, bukan `KeyValue` terpisah, agar isi teks tidak berubah.
- **`InfoTile`** dipertahankan sebagai pembungkus `KeyValue` (masih dirujuk test); `AdminMenuCard` kini sebuah `ListRow`.
- **Bottom sheet "Tambah dosen pengampu"** dibangun di method logika `_addLecturer`, sehingga hanya nama tokennya yang diganti.
- **Font** dibuat sebagai instance statis dari variable font resmi google/fonts dengan fonttools; lisensi di `assets/fonts/OFL-*.txt`.

