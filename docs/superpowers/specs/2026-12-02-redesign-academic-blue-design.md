# Redesign UI SISDIK — Academic Blue

**Tanggal:** 2026-12-02 · **Status:** disetujui pengguna 2026-12-02
**Rujukan:** `docs/phases/design.md` (arah visual), `docs/ui-screens.md` (spesifikasi layar yang akan diperbarui)

## 1. Intent

Aplikasi sudah fungsional dan aman (Phase 1–6 selesai), tetapi tampilannya terasa membosankan. Pengguna ingin SISDIK terasa **lebih hidup, profesional, dan personal** dengan identitas Academic Blue (Modern Minimalism + Swiss Design) sesuai `design.md`, terutama pada layar login.

Warna dan font di `AppTheme` sudah sesuai `design.md`; masalahnya ada pada tata letak, hierarki, ikon, kepadatan, dan interaksi.

## 2. Goals, Non-goals, Anti-goals

**Goals**
- Semua layar (auth, mahasiswa, dosen, Face) dirombak dengan gaya yang sama dan konsisten.
- Login punya ilustrasi kecil beranimasi buatan sendiri.
- Foto profil sungguhan untuk mahasiswa dan dosen (unggah, ganti, hapus).
- Dashboard menyapa pengguna dan menonjolkan tugas terbaru.

**Non-goals**
- Dark mode (tetap pengembangan berikutnya sesuai `design.md` §9).
- Mengubah alur bisnis, autentikasi, liveness, atau kontrak API yang sudah ada (selain penambahan untuk foto).
- Fitur baru di luar foto profil.

**Anti-goals** (gagal meskipun "jalan")
- Tampilan generik mirip template/dashboard AI, gradient berlebihan, shadow tebal, ornamen tanpa fungsi.
- Badge status (dihapus dari `design.md` atas keputusan pengguna).
- Regresi: satu pun dari 86 test backend / 20 test Flutter gagal, atau fitur keamanan melemah.
- Foto profil terlihat oleh orang lain selain pemiliknya.

## 3. Keputusan yang sudah diambil pengguna

| Topik | Keputusan |
|---|---|
| Cakupan | Semua layar dirombak dengan gaya sama (mahasiswa, dosen, auth, Face) |
| Badge | Tidak dipakai; sudah dihapus dari `design.md` |
| Animasi login | **Opsi B**: ilustrasi kecil buatan sendiri — buku terbuka dengan halaman berbalik + toga melayang pelan, palet Academic Blue |
| Foto profil | Upload sungguhan |
| Visibilitas foto | **Hanya pemilik** (Profil dan sapaan Dashboard miliknya) |
| Peran | Mahasiswa dan dosen sama-sama bisa unggah |
| File | JPEG/PNG, maks 2 MB, isi file dicek (magic bytes), bukan hanya ekstensi |
| Penyimpanan | Server memotong persegi dan mengecilkan ke 512×512, nama acak, di luar folder publik |
| Ganti/hapus | Bisa diganti dan dihapus; tanpa foto → avatar inisial di lingkaran biru muda |
| Cara memilih | Galeri atau kamera via `image_picker` |
| Cara merombak | **Fondasi dulu** (theme + komponen bersama), lalu layar per kelompok |
| Proses foto | **Di server** dengan `sharp`: potong, kecilkan, hapus metadata termasuk lokasi GPS |
| Program studi | Tampil di Profil dan Dashboard mahasiswa; **diatur admin**, tidak bisa diubah mahasiswa; nilai dibatasi 4 prodi (lihat §5.6) |

## 4. Approaches

**Perombakan tampilan**
- **A. Fondasi dulu, lalu layar (dipilih).** Token theme lengkap + komponen bersama, lalu layar per kelompok. Konsisten dan sesuai aturan repo "pakai widget bersama".
- B. Langsung per layar. Hasil cepat terlihat tetapi gaya mudah berbeda antarlayar dan perlu dirapikan ulang.
- (Dibuang) Paket UI kit siap pakai — bertentangan dengan identitas Academic Blue dan anti-goal "mirip template".

**Pemrosesan foto**
- **A. Server dengan `sharp` (dipilih).** Menjamin ukuran seragam dan membuang metadata/GPS walau klien mengirim langsung ke API. Konsekuensi: dependensi native baru di backend.
- B. Di HP via `image_picker`. Tanpa dependensi backend, tetapi metadata bisa ikut tersimpan dan bisa diakali.

## 5. Desain

### 5.1 Fondasi visual (Flutter)
- `AppTheme` diperluas menjadi token: warna (`design.md` §2 termasuk `primaryDark #1E40AF`, `primaryLight #DBEAFE`, `warning #F59E0B`, success disamakan `#16A34A`), skala tipografi (24/18/16/14/12), spacing kelipatan 4/8, radius (kartu 16, tombol 12, input 12), shadow sangat tipis.
- Font: tambahkan **Manrope Medium (500)** dan **IBM Plex Sans Medium (500)** (lisensi OFL, dari Google Fonts) karena `design.md` meminta Medium untuk navigasi/informasi akademik.
- Ikon: varian **`Icons.*_rounded`** bawaan Flutter (gaya Material Rounded, tanpa dependensi). *Keputusan saya*: `design.md` mengizinkan "ikon lain yang konsisten"; paket Material Symbols menambah ukuran aplikasi tanpa manfaat berarti.
- Transisi halaman: fade + geser kecil ±200 ms lewat `CustomTransitionPage` GoRouter. Micro-interaction: tombol mengecil sedikit saat ditekan.

### 5.2 Komponen bersama (`lib/core/widgets/`)
Diperbarui: `PrimaryButton`, `SecondaryButton`, `AppTextField`, `AppCard`, `ConfirmDialog`, `AppBottomSheet`, `SkeletonBox`, `EmptyState` (ikon + judul + deskripsi), `ErrorState` (ikon + pesan + Coba lagi), `StatusText`.
Baru: `SectionHeader` (judul + aksi opsional), `InfoTile` (label kecil + nilai), `ProfileAvatar` (foto atau inisial), `AppBottomNav`, `LoginIllustration` (CustomPainter + AnimationController: halaman buku berbalik, toga naik-turun, titik berkelip; durasi ±3 detik berulang, berhenti saat layar tidak aktif).

### 5.3 Layar
Tiap layar mempertahankan semua state wajib (skeleton, error, empty) dan teks fungsional yang sudah ada; urutan komponen disesuaikan `design.md` §6. Sketsa utama:

```
Login                      Dashboard mahasiswa          Profil
┌──────────────────┐       ┌──────────────────────┐     ┌──────────────────┐
│  [ilustrasi buku │       │ (foto) Selamat pagi, │     │     (foto 96)    │
│   + toga anim.]  │       │        Budi          │     │   Ganti foto ✎   │
│  SISDIK          │       │ ┌NIM 2301001 IPK3.50┐│     │ Budi Mahasiswa   │
│  Sistem Inf. Ak. │       │ └───────────────────┘│     │ NIM · IPK        │
│  NIM/NIP [     ] │       │ Tugas terbaru  Lihat │     │ ── Keamanan ──   │
│  Password[    👁]│       │ ┌IF301 · Layout Mob.┐│     │ Ganti Password › │
│  [   Masuk    ]  │       │ │Deadline 8/12 16:59 ││     │ Wajah ›          │
│  Lupa password?  │       │ └───────────────────┘│     │ [Keluar]         │
│  Masuk dg Wajah  │       │ ⌂ Home  ▤ MK  ◯ Profil│     └──────────────────┘
└──────────────────┘       └──────────────────────┘
```
- **Auth:** Splash (logo), Login (ilustrasi B + form muncul bertahap), Lupa Password, Ganti Password (daftar aturan berikon centang), Sesi Berakhir.
- **Mahasiswa:** Dashboard (sapaan + avatar, kartu info NIM, prodi, IPK; prodi `-` bila belum diisi admin), Mata Kuliah (list per semester, nama utama, kode sekunder), Detail MK, Detail Tugas, Profil.
- **Dosen:** Dashboard (sapaan + avatar, info NIP dan jumlah MK diampu, tugas buatannya + jumlah pengumpulan), Mata Kuliah, Detail MK, Daftar Pengumpulan, Form Tugas, Profil (sama seperti mahasiswa tanpa IPK).
- **Face:** layar kamera dengan panduan bingkai wajah, langkah dan instruksi lebih jelas; alur enroll/liveness tidak berubah.
- Bottom Navigation: 3 tab tetap (`Home`, `Courses`, `Profile`) dengan ikon rounded dan indikator aktif biru muda.

### 5.4 Foto profil (backend)
- **Migrasi baru** `6_profile_photos.sql`: kolom `users.photo_filename VARCHAR(100) NULL` dan `users.photo_updated_at TIMESTAMPTZ NULL`. Down migration menghapus kedua kolom. Pengguna yang menjalankan migrasi.
- **Endpoint** (JWT, `requirePasswordChanged`, identitas hanya dari JWT):
  - `PUT /me/photo` — multipart field `photo`, JPEG/PNG ≤ 2 MB, cek MIME + magic bytes; `sharp`: `rotate()` (orientasi EXIF) → potong tengah persegi → 512×512 → JPEG kualitas 85, metadata dibuang. Simpan `uploads/profile-photos/<uuid>.jpg`, hapus file lama, perbarui kolom. → `{hasPhoto: true, photoUpdatedAt}`.
  - `GET /me/photo` — mengembalikan foto milik pengguna yang login (`image/jpeg`, `Cache-Control: private, no-store`); 404 bila belum ada. Tidak ada endpoint untuk foto pengguna lain.
  - `DELETE /me/photo` — hapus file dan kosongkan kolom.
  - `GET /me` ditambah `hasPhoto` dan `photoUpdatedAt`.
- Audit: `PROFILE_PHOTO_UPDATED`, `PROFILE_PHOTO_DELETED` (tanpa metadata file).
- Backup: otomatis ikut karena `backup.sh` mengarsip seluruh `uploads/`.
- Error: `400 VALIDATION_ERROR` (file wajib), `400 FILE_TYPE_NOT_ALLOWED` (bukan JPEG/PNG valid atau gagal didekode), `413 FILE_TOO_LARGE`.

### 5.5 Foto profil (Flutter)
- `image_picker` (galeri/kamera) via bottom sheet "Ambil foto / Pilih dari galeri / Hapus foto".
- Foto diambil lewat Dio dengan token (bukan URL publik) dan disimpan di memori `AuthProvider`; dimuat ulang saat `photoUpdatedAt` berubah.
- `ProfileAvatar` menampilkan inisial (maks 2 huruf) bila tidak ada foto atau gagal dimuat.
- Izin Android: kamera sudah ada; galeri memakai photo picker sistem.

### 5.6 Program studi
- Nilai sah (atau kosong): `Manajemen Informatika`, `Teknik Komputer`, `Teknologi Rekayasa Perangkat Lunak`, `Teknologi Rekayasa Multimedia Grafis`.
- Migrasi `6_profile_photos.sql` (sama dengan foto) menambah `CHECK` pada `students.study_program` terhadap 4 nilai di atas atau `NULL`. Down migration menghapus constraint.
- Admin mengisi lewat script: `create-user --program "<prodi>"`, kolom `program` pada CSV `import-users`, dan script baru `set-program --identifier <NIM> --program "<prodi>"` untuk mahasiswa yang sudah ada. Script menolak nama di luar daftar sebelum menyentuh database; perubahan dicatat audit `STUDY_PROGRAM_SET`.
- API: `GET /me` dan respons login mahasiswa menambah `studyProgram` (string atau `null`). Tidak ada endpoint tulis untuk prodi; test integrity memastikan `studyProgram` di body diabaikan.
- Flutter: Profil mahasiswa menampilkan prodi di bawah nama bersama NIM dan IPK; kartu info Dashboard juga; kosong → `-`.

## 6. Constraints
- Ikuti `.github/copilot-instructions.md`: provider, go_router, dio tunggal, widget bersama, komentar Bahasa Indonesia, query parameterized + zod, migrasi baru (bukan edit lama), perintah DB dijalankan pengguna, **tidak ada git add/commit otomatis**.
- Aturan repo yang bertentangan dengan keputusan pengguna diperbarui: "Tanpa badge" tetap; "tidak ada animasi besar tanpa persetujuan" → dicatat bahwa animasi login B dan transisi halus sudah disetujui.
- `ui-screens.md` diperbarui untuk setiap layar yang dirombak (aturan repo: UI harus mengikuti dokumen itu).
- Test lama harus tetap lulus; test baru: backend foto (unit + DB: validasi, EXIF/GPS terbuang, 512×512, hanya pemilik, ganti menghapus file lama, hapus), Flutter (`ProfileAvatar` inisial/foto, komponen bersama, login ilustrasi tampil).
- Light mode saja.

## 7. Keputusan kecil dari hasil pemeriksaan (keputusan saya, bisa dikoreksi)
- Endpoint foto ditempatkan di modul `auth` bersama `/me` yang sudah ada.
- Ganti password **tidak** menghapus foto profil (berbeda dengan data wajah: foto bukan kredensial login).
- `sharp` diberi batas `limitInputPixels` 40 juta piksel untuk menolak "bom dekompresi" (PNG kecil berdimensi raksasa).
- `design.md` diperbarui dengan bagian "Keputusan yang disepakati" sesuai permintaannya sendiri di §10 (membedakan keputusan, rekomendasi, dan hal yang perlu konfirmasi).
- Migrasi `6_profile_photos.sql` dijalankan pengguna ke `sisdik`; `npm test` memigrasi `sisdik_test` otomatis seperti sekarang.

## 8. Diserahkan ke pelaksana
- Nilai pasti durasi/kurva animasi, ukuran ilustrasi (maks ±160 px tinggi agar form tetap terlihat tanpa scroll di HP 6").
- Pembagian file widget baru dan urutan commit (diusulkan ke pengguna, bukan dijalankan).
- Teks sapaan berdasarkan jam ("Selamat pagi/siang/sore/malam").
