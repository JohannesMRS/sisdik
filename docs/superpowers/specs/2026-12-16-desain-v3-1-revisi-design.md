# Design v3.1: Revisi Beranda, Kelas Saya, Profil, dan Font

## Tujuan
Pengguna menilai hasil v3 masih terasa "AI slop" dan belum teratur. Masalah yang disebut:
- kotak navy melengkung berisi salam di Beranda;
- baris Kelas Saya dosen yang gemuk karena menampilkan jadwal;
- kepala Profil yang belum di tengah;
- bagian informasi diri yang berantakan.

Revisi ini hanya menyentuh tampilan. Aturan `ui-ux-pro-max` tetap jadi acuan:
- tanpa kotak dekoratif;
- hierarki dibangun lewat tipografi dan jarak;
- target sentuh ≥ 48 dp;
- kontras AA;
- menghormati reduced motion.

## Keputusan pengguna (2026-12-16)
- **Kepala Beranda** mengikuti contoh gambar: satu baris di latar halaman berisi sapaan tebal, ikon lonceng dengan titik merah, dan avatar bulat. Tanpa kotak.
- **Sapaan:** "Selamat pagi/siang/sore/malam, {nama depan}!".
- **Lonceng:** membuka Pengumuman. Titik merah muncul bila ada pengumuman yang lebih baru dari kunjungan terakhir. Waktu kunjungan terakhir disimpan lokal di HP (`shared_preferences`), dan backend tidak berubah.
- **Ringkasan angka** tampil sebagai satu baris teks di bawah sapaan, tanpa ubin.
- **Kelas Saya (dosen):** setiap baris hanya berisi nama MK, lalu `kode · rombel`. Tanpa jadwal, SKS, jumlah mahasiswa, dan label Koordinator.
- **Profil:**
  - foto 96 di tengah, dengan nama, peran, dan "Ganti foto" di bawahnya;
  - foto dipotong dengan `image_cropper` (geser, pinch-zoom, bingkai lingkaran) sebelum diunggah;
  - informasi diri berupa daftar ber-ikon dengan label kecil di atas nilainya.
- **Font:**
  - **Satoshi** untuk sapaan, judul, dan angka besar;
  - **Instrument Sans** untuk isi, label, dan tombol;
  - Atkinson Hyperlegible Mono tetap untuk data;
  - Plus Jakarta Sans dilepas.

## Desain

### Font
- **Instrument Sans:** OFL, dari Google Fonts. Instance statis 400, 500, 600, dan 700 disimpan di `assets/fonts/`, bersama `OFL-InstrumentSans.txt`.
- **Satoshi:** dari Fontshare, berlisensi ITF Free Font License (boleh disematkan di aplikasi). Instance 500 dan 700 disimpan di `assets/fonts/`, bersama berkas lisensinya.
- **`AppFonts`:**
  - `display` = 'Satoshi';
  - `ui` = 'InstrumentSans';
  - `mono` tetap.
- **Pembagian di `AppText`:**
  - `display`, `title`, `heading`, dan `statValue` (bila bukan mono) memakai Satoshi;
  - selebihnya memakai Instrument Sans.

### Kepala Beranda (`HomeHeader`, menggantikan `GradientHeader`)
```
Selamat malam, Budi!                 🔔•  (foto)
IPK 3.50  ·  84 SKS  ·  2 tugas aktif
```
- **Sapaan:**
  - Satoshi 22/700, warna `foreground`, satu baris dengan ellipsis;
  - diberi `Semantics(header)`;
  - nama depan = kata pertama dari `name`.
- **Lonceng:**
  - `IconButton` 48×48, ikon `notifications_none_rounded` 24;
  - titik `danger` 8 dp di pojok kanan atas ikon;
  - tooltip "Pengumuman", ditambah ", ada yang baru" bila titik tampil.
- **Avatar:** 40, diketuk membuka tab Profil.
- **Ringkasan:**
  - satu baris `Text.rich` dengan angka di font mono dan pemisah `·`;
  - item yang datanya kosong tidak ditampilkan;
  - admin: Mahasiswa · Dosen · Prodi · MK;
  - dosen: kelas diampu · tugas dibuat.
- **Tata letak:** tanpa latar, padding gutter, berada di dalam `SafeArea`. Jarak antarbagian di bawahnya 24.
- **Tanda baru:**
  - `AnnouncementSeenStore` membaca dan menulis `announcements.lastSeenAt` per user id;
  - titik tampil bila `publishedAt` terbaru dari daftar pengumuman di `GET /home` lebih besar dari `lastSeenAt`;
  - membuka Pengumuman menyimpan waktu sekarang.

### Kelas Saya
- **Baris:** judul = nama MK (bodyMedium), subjudul = `kode · rombel` (mono caption), lalu ikon tonal dan chevron.
- **Bagian Riwayat** memakai format yang sama, dengan label periode di subjudul.

### Profil
- **`ProfileHeader`:** tersusun vertikal dan rata tengah. Avatar 96 (diketuk membuka sheet foto), nama `title` di tengah, peran caption, lalu `TextButton` "Ganti foto". Tanpa kartu.
- **`ProfilePhotoSheet._pick`:**
  - setelah `image_picker`, memanggil `ImageCropper().cropImage` dengan rasio 1:1, `CropStyle.circle`, dan judul "Sesuaikan foto";
  - kalau dibatalkan, tidak ada yang diunggah.
- **AndroidManifest:** ditambah `com.yalantis.ucrop.UCropActivity`.
- **`ProfileAboutSection`:**
  - `ListGroup` berisi satu `ListRow` per data, dengan ikon (`mail`, `chat`, `wc`, `school` untuk Gelar, `notes` untuk Bio);
  - label caption di atas nilai (body);
  - nilai kosong ditampilkan sebagai "-";
  - tombol Ubah tetap ada.

## Batasan
- Branch `design`. Setiap task berhenti untuk di-commit pengguna. Jangan `dart format` file lama.
- Backend tidak berubah.
- Test yang memeriksa teks yang sengaja dihapus disesuaikan, dan setiap penyesuaiannya dicatat:
  - `lecturer_screens_test` "Koordinator" dan `'TRPL301 · Pemrograman Mobile'`;
  - test ubin ringkasan di `home_design_test`;
  - test `ProfileHeader` berbentuk kartu.

## Bukan sasaran
- Notifikasi push dan status baca di server.
- Mengubah layar lain di luar yang disebut di atas.
