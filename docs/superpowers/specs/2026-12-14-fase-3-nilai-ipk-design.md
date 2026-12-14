# Fase 3 — Nilai Akhir, Pengesahan Kaprodi, IPS/IPK, Transkrip

Tanggal: 2026-12-14 · Status: menunggu persetujuan pengguna

## 1. Tujuan dan alasan
SISDIK menjadi sumber nilai resmi Jurusan KI (pengganti fungsi SIAKAD untuk jurusan). Nilai akhir diisi dosen, disahkan Kaprodi, lalu IPS/IPK dan transkrip mahasiswa dihitung otomatis. Karena data resmi, setiap perubahan harus terlacak dan nilai yang sudah disahkan tidak bisa diubah diam-diam.

## 2. Sasaran
1. Dosen pengampu mengisi nilai akhir angka 0–100 per mahasiswa per kelas; huruf dan bobot keluar otomatis.
2. Alur status per kelas: **draft → dikunci (diajukan) → disahkan Kaprodi**; Kaprodi dapat mengembalikan ke dosen dengan catatan.
3. Nilai yang sudah disahkan hanya berubah lewat **permintaan revisi** (dosen mengajukan nilai baru + alasan, Kaprodi menyetujui/menolak); nilai lama → baru tercatat di audit.
4. IPS per semester dan IPK dihitung dari nilai **yang sudah disahkan** saja.
5. Mahasiswa melihat nilai per kelas (setelah disahkan), IPK, total SKS, dan transkrip per semester.
6. **Import riwayat nilai lama** (dari ekspor SIAKAD) lewat CSV oleh Admin Prodi, lalu disahkan Kaprodi sekali jalan.
7. `students.gpa` (IPK ketikan admin) dipensiunkan; semua tampilan IPK memakai hasil hitung.

## 3. Bukan sasaran
- Bobot komponen otomatis (tugas/UTS/UAS) — dosen mengisi angka akhir sendiri; rata-rata tugas dan persen hadir hanya ditampilkan sebagai acuan.
- Cetak transkrip resmi bertanda tangan/PDF (bisa fase berikutnya).
- KRS / pengambilan MK oleh mahasiswa.
- Sinkronisasi dua arah dengan SIAKAD.

## 4. Anti-sasaran (gagal walau "jalan")
- Nilai disahkan bisa diubah tanpa jejak.
- Mahasiswa melihat nilai draft/dikunci sebelum disahkan.
- Dosen atau Kaprodi prodi lain bisa mengisi/mengesahkan nilai kelas yang bukan wewenangnya.
- IPK berbeda antara profil, transkrip, dan layar dosen wali (harus satu fungsi hitung).

## 5. Skala nilai (keputusan pengguna)
| Huruf | Rentang angka | Bobot |
|---|---|---|
| A | 81–100 | 4 |
| B | 71–80,9 | 3 |
| C | 61–70,9 | 2 |
| D | 41–60,9 | 1 |
| E | 0–40,9 | 0 |

Angka disimpan 1 desimal (seperti nilai tugas 2A). Batas memakai `>=`: 81,0 = A, 80,9 = B. *(Panggilan saya: rentang "71–80" dibaca sampai sebelum 81 agar angka desimal tidak jatuh di celah.)*
IPS = Σ(bobot × SKS) ÷ ΣSKS MK semester itu; IPK = sama untuk seluruh MK yang dihitung, dua desimal, dibulatkan setengah ke atas.

## 6. Pendekatan
- **(dipilih) Satu tabel nilai MK per mahasiswa per periode** (`course_grades`) untuk nilai dari kelas SISDIK maupun hasil impor, dengan status per baris dan batch pengesahan per kelas/impor. IPS/IPK dihitung saat dibaca. Satu sumber, satu fungsi hitung.
- Tabel terpisah untuk nilai impor vs nilai kelas — ditolak: dua jalur hitung IPK, rawan selisih.
- Menyimpan IPK hasil hitung di `students` — ditolak: bisa basi setelah revisi; hitung saat dibaca cukup cepat untuk skala jurusan.

Riwayat nilai lama: **import CSV per MK** (keputusan pengguna, opsi a).

## 7. Desain

### 7.1 Data (migrasi 13)
- `grade_batches (id, kind class|import, class_id NULL, study_program_id, academic_period_id NULL, status draft|submitted|approved|returned, submitted_by, submitted_at, reviewed_by, reviewed_at, review_note, created_by, created_at)`
  - kind `class`: satu batch per kelas (UNIQUE class_id). kind `import`: satu batch per file impor.
- `course_grades (id, batch_id, student_id, course_id, academic_period_id, score NUMERIC(4,1) NULL, letter CHAR(1), points SMALLINT, source class|import, created_at, updated_at, updated_by)`
  - UNIQUE `(student_id, course_id, academic_period_id)`.
  - `score` NULL hanya untuk impor yang hanya membawa huruf.
  - Status mengikuti batch (bukan per baris).
- `grade_revisions (id, course_grade_id, old_score, old_letter, new_score, new_letter, reason, requested_by, requested_at, status pending|approved|rejected, decided_by, decided_at, decision_note)` — paling banyak satu `pending` per nilai (indeks unik parsial).
- `students.gpa`: dihapus di migrasi ini setelah semua pembaca dialihkan (Down mengembalikan kolom, nilai NULL→0).

### 7.2 MK yang diulang
Bila mahasiswa punya lebih dari satu nilai disahkan untuk MK yang sama (periode berbeda), **IPK memakai nilai dengan periode terbaru**; transkrip menampilkan semua, yang lama ditandai "diulang". *(Panggilan saya; beri tahu bila aturan kampus memakai nilai terbaik.)*

### 7.3 Alur nilai kelas
1. **Draft**: semua dosen pengampu kelas boleh mengisi/mengubah angka (simpan per baris). Layar menampilkan acuan: rata-rata nilai tugas 2A dan persen hadir 2B.
2. **Kunci & ajukan**: hanya **koordinator**; syarat semua anggota aktif sudah punya angka. Batch → `submitted`, nilai tidak bisa diubah dosen.
3. **Kaprodi** (jabatan `kaprodi` aktif hari ini untuk prodi rombel kelas) melihat daftar batch `submitted` prodinya → **Sahkan** (`approved`) atau **Kembalikan** dengan catatan wajib (`returned`, dosen bisa mengedit lagi lalu mengajukan ulang).
4. Kelas hanya bisa dinilai di periode aktif atau periode lampau (tidak untuk periode mendatang). Anggota yang dikeluarkan tidak wajib dinilai.
5. **Revisi** setelah `approved`: dosen pengampu mengajukan nilai baru + alasan per mahasiswa → Kaprodi setujui (nilai berubah, audit `GRADE_REVISED {from, to}`) atau tolak.
6. Kaprodi tidak bisa mengesahkan kelas yang ia ampu sendiri? — **boleh** (kampus kecil, Kaprodi sering mengajar); dicatat di audit. *(Panggilan saya.)*

### 7.4 Import riwayat nilai (Admin Prodi)
- CSV kolom: `nim, kode_mk, tahun_akademik (2024/2025), periode (ganjil|genap), nilai_angka, nilai_huruf` — salah satu dari angka/huruf wajib; bila keduanya ada harus konsisten dengan skala.
- Validasi per baris (pola import mahasiswa 1A, semua-atau-tidak): mahasiswa dan MK harus di prodi admin; periode harus sudah ada (dibuat Admin Jurusan; boleh nonaktif); tidak boleh periode aktif/mendatang; tidak boleh duplikat dengan nilai yang sudah ada.
- Pratinjau → simpan sebagai batch `import` berstatus `submitted` → Kaprodi mengesahkan/mengembalikan seperti nilai kelas. Batch yang dikembalikan bisa dihapus Admin Prodi lalu diimpor ulang.
- MK lama yang tidak ada di katalog harus ditambahkan Admin Prodi lebih dulu (pesan error menyebut kode MK-nya).

### 7.5 Tampilan
- **Dosen › Detail Kelas › Nilai Akhir**: daftar mahasiswa (NIM, nama, acuan tugas & hadir, kolom angka, huruf otomatis), status batch, tombol *Kunci & ajukan* (koordinator), catatan Kaprodi bila dikembalikan, *Ajukan revisi* per baris setelah disahkan.
- **Dosen dengan jabatan Kaprodi › menu Pengesahan Nilai**: tab *Menunggu* (kelas & impor), rincian, *Sahkan* / *Kembalikan*; tab *Revisi*.
- **Dosen wali › Rombel perwalian**: IPK & SKS tiap mahasiswa (hanya lihat).
- **Mahasiswa**: Detail Kelas menampilkan nilai akhir (huruf + angka) setelah disahkan; Profil menampilkan IPK & total SKS dari hitungan; layar **Transkrip** per semester (MK, SKS, huruf, IPS) + IPK.
- **Admin Prodi › Import nilai lama**: unggah CSV, pratinjau error per baris, kirim.

### 7.6 Keamanan & audit
- Semua akses lewat kepemilikan (pengampu kelas / jabatan kaprodi aktif untuk prodi / admin prodi untuk prodinya), lainnya 404 + `ACCESS_DENIED`.
- Audit: `FINAL_GRADE_SAVED {studentId, from, to}`, `GRADE_BATCH_SUBMITTED`, `GRADE_BATCH_APPROVED`, `GRADE_BATCH_RETURNED {note}`, `GRADE_REVISION_REQUESTED`, `GRADE_REVISED {from, to}`, `GRADE_REVISION_REJECTED`, `GRADE_IMPORT_CREATED {rows}`, `GRADE_IMPORT_DELETED`.
- Pengubahan status memakai transaksi + `SELECT … FOR UPDATE` pada batch agar simpan draft dan kunci tidak balapan.

### 7.7 Data demo
- Mahasiswa angkatan 2024 TRPL (2405101001–002): impor riwayat semester 1–4 (sudah disahkan) agar transkrip langsung terisi.
- TRPL301 TRPL 3A: nilai draft sebagian; satu kelas lain berstatus `submitted` agar Kaprodi (`198502022010012002`) punya antrean.
- Periode 2024/2025–2025/2026 (nonaktif) ditambahkan bila belum ada.

## 8. Pembagian kerja
- **3A — Backend**: migrasi 13, fungsi skala & hitung IPS/IPK, nilai kelas + alur pengesahan + revisi, import, pengalihan `gpa`.
- **3B — Flutter**: layar dosen, Kaprodi, mahasiswa (nilai, transkrip), admin import; seed, dokumen, uji HP.
Satu plan dengan checkpoint per task; setiap task berhenti untuk commit oleh pengguna.

## 9. Batasan
- Tidak ada commit otomatis; tidak `dart format` file lama; DB `sisdik` diperbarui setelah izin pengguna.

## 10. Keputusan yang saya ambil (silakan dikoreksi)
- Batas huruf memakai `>=` (81,0 = A; 80,9 = B).
- MK diulang: IPK memakai nilai periode terbaru.
- Hanya koordinator yang mengunci & mengajukan; semua pengampu boleh mengisi draft.
- Kaprodi boleh mengesahkan kelas yang ia ampu sendiri (tercatat di audit).
- Impor membutuhkan periode lama sudah dibuat Admin Jurusan; MK lama harus ada di katalog.
- Nilai impor boleh hanya huruf (angka kosong).
- `students.gpa` dihapus di migrasi 13.
