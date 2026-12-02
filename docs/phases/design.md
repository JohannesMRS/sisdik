# SISDIK — ACADEMIC BLUE DESIGN CONCEPT

> **Digantikan (2026-12-02).** Konsep ini sudah tidak berlaku untuk tampilan aplikasi. Rujukan visual yang berlaku: [`docs/DESIGN_SYSTEM.md`](../DESIGN_SYSTEM.md) (Design System v2), dengan token di `mobile_app/lib/core/theme/app_theme.dart`. Dokumen ini disimpan sebagai arsip keputusan.

## 1. Design Direction

SISDIK (Sistem Informasi Akademik) akan menggunakan **Academic Blue** sebagai identitas visual utama dengan pendekatan Modern Minimalism yang dipadukan dengan Swiss Design.

Tujuan desain adalah menciptakan aplikasi akademik yang profesional, modern, bersih, terstruktur, dan nyaman digunakan dalam jangka panjang.

Karakter visual yang ingin dibangun:

- Professional: memberikan kesan kredibel dan institusional.
- Minimalist: menghindari elemen visual yang tidak memiliki fungsi.
- Structured: menyajikan informasi akademik secara sistematis.
- Approachable: tetap terasa modern, ramah, dan nyaman digunakan mahasiswa.
- Functional: mengutamakan kemudahan navigasi dan keterbacaan informasi.

Hindari tampilan aplikasi yang terlalu dekoratif, penggunaan gradient berlebihan, shadow tebal, ornamen tidak relevan, serta desain dashboard generik yang terlalu menyerupai template AI.

## 2. Color System

Academic Blue menjadi warna identitas utama SISDIK.

Palet warna yang direkomendasikan:

| Token | Hex | Penggunaan |
|---|---|---|
| Primary | #2563EB | Tombol utama dan elemen interaktif |
| Primary Dark | #1E40AF | Active state dan penekanan |
| Primary Light | #DBEAFE | Background elemen biru |
| Background | #F8FAFC | Background halaman |
| Surface | #FFFFFF | Card dan container |
| Text Primary | #0F172A | Heading dan teks utama |
| Text Secondary | #64748B | Deskripsi dan informasi pendukung |
| Border | #E2E8F0 | Garis pembatas |
| Success | #16A34A | Status berhasil |
| Warning | #F59E0B | Status peringatan |
| Error | #DC2626 | Status kesalahan |

Proporsi penggunaan warna:
- 60% background dan surface.
- 30% typography serta elemen netral.
- 10% primary blue dan aksen.

Hindari penggunaan warna biru secara berlebihan. Warna tersebut harus menjadi identitas visual, bukan mendominasi seluruh komponen aplikasi.

## 3. Typography

Gunakan kombinasi dua keluarga font:

**Primary Font: Manrope**
- Heading: Bold.
- Subheading: SemiBold.
- Button: SemiBold.
- Navigation: Medium.

**Secondary Font: IBM Plex Sans**
- Body Text: Regular.
- Informasi akademik: Regular atau Medium.
- Metadata: Regular.
- Supporting Text: Regular.

Rekomendasi hierarki ukuran:

| Komponen | Ukuran |
|---|---|
| Page Heading | 24 px |
| Section Heading | 18 px |
| Card Heading | 16 px |
| Body Text | 14 px |
| Supporting Text | 12 px |
| Button Text | 14 px |

Pastikan penggunaan font konsisten dan tidak menciptakan terlalu banyak variasi tipografi.

## 4. Layout and Spacing

Gunakan pendekatan Swiss Design dalam pengaturan layout.

Prinsip utama:
- Hierarki informasi harus jelas.
- Alignment konsisten.
- Gunakan whitespace secara optimal.
- Hindari layout yang terlalu padat.
- Pastikan setiap komponen memiliki fungsi yang jelas.

Rekomendasi spesifikasi:
- Card Radius: 12–16 px.
- Button Radius: 10–12 px.
- Input Radius: 12 px.
- Spacing System: kelipatan 4 px dan 8 px.
- Shadow: sangat tipis dan subtle.
- Border: gunakan warna netral dengan ketebalan minimal.

## 5. Component Design

Seluruh komponen harus memiliki konsistensi visual.

Komponen yang perlu diperhatikan:

- Primary Button.
- Secondary Button.
- Text Field.
- Information Card.
- Bottom Navigation.
- Section Header.
- Dialog dan Modal.
- Loading State.
- Empty State.
- Error State.

Gunakan Material Symbols Rounded atau ikon lain yang konsisten.

Hindari mencampurkan terlalu banyak gaya ikon dalam satu aplikasi.

## 6. Screen Design Guidelines

### A. Login

Login harus terlihat sederhana, profesional, dan mudah dipahami.

Elemen:
- Illustrasi animasi agar terlihat lebih hidup
- Logo dan identitas SISDIK.
- Heading dan deskripsi singkat.
- Input NIM.
- Input Password.
- Tombol Login.
- Fitur lupa password.

Prioritaskan kemudahan penggunaan dan keterbacaan. Hindari ilustrasi besar atau dekorasi yang tidak diperlukan.

### B. Dashboard

Dashboard merupakan halaman utama mahasiswa.

Susunan informasi yang direkomendasikan:

1. Greeting dan nama mahasiswa.
2. Informasi singkat mahasiswa.
3. Section tugas terbaru.
4. Daftar tugas dalam bentuk card.
5. Bottom Navigation.

Prioritaskan informasi tugas terbaru sebagai konten utama.

Hindari memasukkan terlalu banyak statistik atau informasi yang sebenarnya tidak dibutuhkan mahasiswa.

### C. Mata Kuliah

Halaman mata kuliah menampilkan seluruh mata kuliah mahasiswa dari berbagai semester.

Rekomendasi:
- Pengelompokan berdasarkan semester.
- Gunakan list atau card sederhana.
- Nama mata kuliah sebagai informasi utama.
- Kode mata kuliah sebagai informasi sekunder.
- Jarak antaritem yang konsisten.

Utamakan tampilan list yang efisien agar mahasiswa mudah menemukan mata kuliah.

### D. Profil

Halaman profil berfungsi sebagai pusat informasi identitas dan pengaturan akun.

Elemen:
- Foto Profil
- Nama mahasiswa.
- NIM.
- Informasi IPK.
- Menu ganti password.
- Tombol logout.

Susun informasi secara terstruktur dan hindari terlalu banyak card yang tidak diperlukan.

## 7. Interaction Design

Interaksi harus terasa responsif tetapi tidak berlebihan.

Rekomendasi:
- Micro-interaction ketika tombol ditekan.
- Transisi antarhalaman yang halus.
- Feedback visual untuk setiap aksi pengguna.
- Skeleton loading ketika data sedang dimuat.
- Empty state ketika belum terdapat data.
- Error state yang memberikan informasi jelas.

Animasi harus mendukung pengalaman pengguna, bukan sekadar dekorasi.

## 8. Accessibility and Usability

Pastikan desain memperhatikan:
- Kontras warna yang memadai.
- Ukuran teks yang mudah dibaca.
- Touch target yang nyaman.
- Navigasi yang konsisten.
- Informasi tidak hanya dibedakan melalui warna.
- Tampilan tetap nyaman pada berbagai ukuran layar.

## 9. Dark Mode

Dark Mode dapat dipertimbangkan sebagai pengembangan berikutnya.

Jika diimplementasikan, gunakan pendekatan dark neutral dengan aksen Academic Blue.

Jangan sekadar membalik seluruh warna light mode. Setiap komponen harus dievaluasi kembali agar kontras dan keterbacaannya tetap baik.

## 10. Design Documentation

Seluruh keputusan desain nantinya didokumentasikan dalam file `design.md`.

Dokumentasi tersebut diharapkan mencakup:

1. Design Philosophy.
2. Design Direction.
3. Color System.
4. Typography.
5. Spacing System.
6. Component Guidelines.
7. Navigation Guidelines.
8. Screen Design Guidelines.
9. Iconography.
10. Interaction Design.
11. Accessibility.
12. Dark Mode.

Dokumen harus membedakan:
- Keputusan desain yang sudah disepakati.
- Rekomendasi desain.
- Hal yang masih membutuhkan konfirmasi.

## 11. Technical Considerations

SISDIK merupakan aplikasi mobile berbasis Flutter.

Implementasi desain harus mempertimbangkan:
- Arsitektur project yang sudah ada.
- Struktur folder dan pemisahan komponen.
- ThemeData dan Material 3.
- Reusable Widgets.
- Konsistensi antarhalaman.
- Kompatibilitas dengan berbagai ukuran layar.

Perubahan desain tidak boleh mengganggu business logic, autentikasi, komunikasi API, database, maupun fitur keamanan yang sudah berjalan.

## 12. Final Design Identity

Identitas visual yang direkomendasikan:

| Kategori | Pilihan |
|---|---|
| Design Style | Modern Minimalism |
| Visual Influence | Swiss Design |
| Color Identity | Academic Blue |
| Primary Color | #2563EB |
| Background | #F8FAFC |
| Surface | #FFFFFF |
| Primary Font | Manrope |
| Supporting Font | IBM Plex Sans |
| Iconography | Material Symbols Rounded |
| Layout | Structured & Whitespace-oriented |
| UI Character | Professional, Clean, Modern |

**Design Philosophy:**

SISDIK harus menjadi aplikasi akademik yang mengutamakan kejelasan informasi, kemudahan navigasi, konsistensi visual, dan kenyamanan pengguna. Setiap elemen visual harus memiliki tujuan yang jelas serta mendukung pengalaman mahasiswa dalam mengakses informasi akademik. 

## 13. Keputusan yang Disepakati (2026-12-02)

**Sudah disepakati pengguna**
- Semua layar (auth, mahasiswa, dosen, Face) memakai gaya Academic Blue yang sama.
- Tanpa badge (dihapus dari dokumen ini).
- Login memakai ilustrasi kecil beranimasi buatan sendiri: buku terbuka dengan halaman berbalik, toga melayang, titik berkelip (opsi B dari tiga mockup).
- Foto profil sungguhan (mahasiswa & dosen), hanya terlihat pemiliknya; JPEG/PNG ≤ 2 MB; server memotong 512×512 dan membuang metadata termasuk lokasi GPS; bisa diganti/dihapus; tanpa foto → inisial.
- Program studi tampil di Profil & Dashboard mahasiswa, diatur admin, dibatasi: Manajemen Informatika, Teknik Komputer, Teknologi Rekayasa Perangkat Lunak, Teknologi Rekayasa Multimedia Grafis.

**Rekomendasi yang diterapkan (keputusan implementasi)**
- Ikon `Icons.*_rounded` bawaan Flutter (gaya Material Rounded) alih-alih paket Material Symbols.
- Font Medium ditambahkan (Manrope Medium dari Fontsource subset Latin, IBM Plex Sans Medium), OFL.
- Transisi halaman fade+geser ±200 ms, muncul bertahap (`FadeSlideIn`), tombol mengecil saat ditekan.
- Sapaan berdasarkan jam; status tugas berikon; ukuran file KB/MB; label riwayat password mudah dibaca.

**Masih perlu konfirmasi / pengembangan berikutnya**
- Dark mode (§9).
- Menghormati pengaturan "kurangi gerakan" perangkat untuk ilustrasi login.
