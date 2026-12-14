# Fase 2A — Link Pertemuan, Pengumpulan Sekali dengan Review, dan Penilaian Tugas

Tanggal: 2026-12-14 · Status: disetujui pengguna · Lanjutan dari Fase 1 (`2026-12-13-fase-1-struktur-akademik-design.md`).

## 1. Maksud dan alasan
Setelah Fase 1B, kelas (MK × rombel × periode) sudah punya dosen pengampu, anggota, dan tugas essay + lampiran. Fase 2 mengisi aktivitas kelas. Fase 2 dipecah (keputusan pengguna 2026-12-14):
- **2A (dokumen ini)**: link pertemuan daring per kelas, pengumpulan tugas berupa jawaban teks dan/atau file yang **hanya bisa dikirim satu kali** setelah **review**, dan penilaian tugas oleh dosen.
- **2B (dokumen terpisah)**: presensi dengan kode 6 digit dari dosen + verifikasi wajah opsional per sesi.

Alasan pengumpulan sekali: pengguna ingin aturan yang jelas; karena kiriman tidak bisa diganti, mahasiswa wajib memeriksa jawaban dulu.

## 2. Sasaran
1. Dosen pengampu menyimpan satu link pertemuan per kelas; mahasiswa anggota membukanya dari detail kelas.
2. Mahasiswa menjawab tugas dengan mengetik langsung di HP, melampirkan file, atau keduanya.
3. Sebelum mengirim, mahasiswa melihat layar review; kiriman bersifat final.
4. Dosen membaca jawaban/file dan memberi skor 0–100 + komentar; mahasiswa melihatnya.

## 3. Bukan sasaran
- Presensi (2B). Nilai akhir, bobot komponen, penguncian/pengesahan Kaprodi, IPK (Fase 3).
- Membuka kembali kiriman (mis. dosen mengizinkan kirim ulang). Bila nanti dibutuhkan, dibuat fitur terpisah.
- Editor teks kaya (format tebal/daftar), penyimpanan draf jawaban di server.

## 4. Anti-sasaran
- Mahasiswa bisa mengirim dua kali lewat API atau dua ketukan cepat.
- Nilai/jawaban mahasiswa terlihat oleh mahasiswa lain atau dosen yang bukan pengampu kelas.
- Riwayat kiriman lama (sebelum 2A, berversi) hilang atau rusak.

## 5. Keputusan pengguna
| Topik | Keputusan |
|---|---|
| Pembagian | 2A = link pertemuan + pengumpulan + penilaian; 2B = presensi |
| Presensi (2B) | Kode 6 digit dari dosen, verifikasi wajah + liveness opsional per sesi |
| Pengumpulan | Hanya **satu kali**; ada **review** sebelum kirim |
| Bentuk jawaban | **Gabungan**: jawaban teks di HP dan/atau file; minimal salah satu |
| Penilaian | Skor 0–100 + komentar, masih bisa diubah (belum resmi) |

## 6. Pendekatan yang dipertimbangkan
- **Kirim ulang diperbolehkan + tanda "perlu dinilai ulang"**: luwes untuk revisi, tetapi pengguna memilih aturan sekali kirim.
- **Kirim sekali tanpa review**: paling sederhana, tetapi kesalahan pilih file tidak bisa diperbaiki → ditolak.
- **Dipilih: kirim sekali + review wajib** (lihat §7.3).
- Nilai disimpan **per tugas × mahasiswa** (tabel terpisah), bukan kolom di `assignment_submissions`, agar mahasiswa yang tidak mengumpulkan tetap bisa diberi nilai dan kiriman lama berversi tidak perlu diubah.

## 7. Desain

### 7.1 Model data — migrasi 11 (`11_class_activity.sql`)
- `classes.meeting_url VARCHAR(500) NULL`, CHECK diawali `https://`.
- `assignment_submissions`:
  - `answer_text TEXT NULL`, CHECK panjang ≤ 20.000 karakter.
  - Kolom file (`original_filename`, `stored_filename`, `mime_type`, `size_bytes`, `sha256`) menjadi NULL-able; CHECK `submission_file_complete` = kelimanya terisi semua atau kosong semua; CHECK `submission_has_content` = ada teks (tidak kosong setelah trim) atau ada file.
- `assignment_grades (assignment_id FK, student_id FK, submission_id FK NULL, score NUMERIC(4,1) CHECK 0–100, comment VARCHAR(2000) NULL, graded_by FK lecturers, graded_at TIMESTAMPTZ)`, PK (`assignment_id`, `student_id`).
- Down tersedia (data teks/nilai hilang; baris tanpa file dihapus sebelum kolom file dikembalikan NOT NULL).

### 7.2 Link pertemuan
- `PUT /lecturer/classes/:classId/meeting-url` `{meetingUrl: string|null}`; hanya dosen pengampu kelas (lainnya 404 + `ACCESS_DENIED`); URL harus `https://`, ≤ 500 karakter, valid menurut `URL`. Audit `CLASS_MEETING_URL_UPDATED`.
- `meetingUrl` disertakan di detail/daftar kelas dosen dan mahasiswa.
- Flutter: dosen mengubahnya di detail kelas (sheet dengan field + Simpan/Hapus); mahasiswa melihat tombol *Buka link pertemuan* (membuka browser luar) bila ada.

### 7.3 Pengumpulan sekali dengan review
- `POST /student/assignments/:id/submissions` (multipart): field `answerText` (opsional) dan `file` (opsional). Validasi:
  - minimal salah satu ada (`answerText` setelah trim tidak kosong, atau `file`) → selain itu 400 `SUBMISSION_EMPTY`;
  - `answerText` ≤ 20.000 karakter → 400 `VALIDATION_ERROR`;
  - file divalidasi seperti sekarang (`SUBMISSION_KINDS`, 10 MB);
  - deadline lewat → 400 `DEADLINE_PASSED`;
  - sudah pernah mengumpulkan (termasuk kiriman lama sebelum 2A) → **409 `ALREADY_SUBMITTED`**. Dijamin atomik oleh indeks unik `uq_submission_latest` (insert tanpa mematikan `is_latest` kiriman lama; konflik → 409), bukan hanya oleh pengecekan awal.
- File ditulis ke disk setelah insert berhasil dalam transaksi; bila commit gagal, file dihapus.
- Detail tugas mahasiswa mengembalikan `submission: {answerText, file: {filename, sizeBytes}|null, submittedAt} | null` (kiriman terbaru) dan `grade` (§7.4). Riwayat lama tetap bisa dilihat di `GET …/submissions`.
- Flutter mahasiswa (detail tugas):
  - Belum mengumpulkan & sebelum deadline: field "Jawaban" multiline (penghitung `x/20000`) + pilih file opsional + tombol **Periksa & Kirim** (aktif bila ada teks atau file).
  - Layar **Periksa sebelum mengirim**: jawaban lengkap (teks baca-saja), kartu file + tombol *Buka file* (bila ada file, **wajib dibuka** dulu), kotak centang *"Saya sudah memeriksa jawaban dan paham pengumpulan hanya bisa dilakukan satu kali."*, tombol *Ubah* (kembali) dan **Kirim final** (aktif bila syarat terpenuhi). Kirim final menampilkan progres; ketukan kedua diabaikan.
  - Sudah mengumpulkan: tampil "Terkirim <waktu>", jawaban (dapat diseleksi), file, dan nilai bila ada. Tidak ada tombol kirim.
  - Jawaban yang diketik tidak hilang saat berpindah ke layar review dan kembali.

### 7.4 Penilaian
- `GET /lecturer/assignments/:id/submissions` berubah: daftar **semua anggota aktif kelas** + anggota yang sudah dikeluarkan tetapi punya kiriman, masing-masing `{studentId, name, nim, submission: {id, submittedAt, hasAnswer, file|null} | null, grade: {score, comment, gradedAt, gradedBy} | null}`, ditambah ringkasan `{memberCount, submittedCount, gradedCount}`.
- `GET /lecturer/assignments/:id/students/:studentId` → detail satu mahasiswa: jawaban teks lengkap, file, nilai.
- `PUT /lecturer/assignments/:id/students/:studentId/grade` `{score: 0–100 (≤ 1 desimal), comment?: ≤ 2000}`:
  - mahasiswa harus anggota kelas (aktif, atau dikeluarkan tetapi punya kiriman) → selain itu 404;
  - tanpa kiriman hanya boleh setelah deadline → 400 `NOT_SUBMITTED_YET`;
  - upsert; `submission_id` = kiriman terbaru (atau NULL). Audit `GRADE_SAVED` dengan `{from, to}` skor (tanpa isi komentar).
- Semua dosen pengampu kelas boleh menilai. Mahasiswa melihat skor + komentar di detail tugas segera setelah disimpan.
- Flutter dosen: layar Pengumpulan menampilkan ringkasan dan daftar mahasiswa dengan status *Belum mengumpulkan* / *Belum dinilai* / skor; ketuk → layar **Penilaian** (jawaban teks, buka file, field skor + komentar, Simpan).

### 7.5 Keamanan dan audit
- Semua query lewat keanggotaan kelas (`class_members.removed_at IS NULL` untuk mahasiswa) dan `class_lecturers` untuk dosen; data di luar itu → 404 + `ACCESS_DENIED`.
- Mahasiswa yang dikeluarkan tidak bisa mengirim/melihat; nilainya tetap tersimpan.
- Audit baru: `CLASS_MEETING_URL_UPDATED`, `GRADE_SAVED`; `SUBMISSION_UPLOADED` kini metadata `{hasAnswer, hasFile}`.

## 8. Data demo
Seed menambahkan link pertemuan contoh pada TRPL301 TRPL 3A, satu kiriman teks dari `2505101002`, dan satu nilai. DB `sisdik` dikosongkan + seed ulang **setelah izin pengguna**.

## 9. Batasan
- Migrasi harus jalan di database kosong dan di database hasil Fase 1B.
- Tidak menjalankan `dart format` pada file lama; tidak ada commit otomatis.

## 10. Diserahkan ke pembuat
Tata letak detail layar, teks bantuan, dan nama widget mengikuti design system yang ada.

## 11. Keputusan yang saya ambil (silakan dikoreksi)
- Skor boleh satu desimal (mis. 87,5).
- File pengumpulan tetap PDF/DOCX/PPTX/ZIP.
- Nilai untuk mahasiswa tanpa kiriman hanya setelah deadline.
- Kiriman lama berversi dihitung "sudah mengumpulkan" sehingga tidak bisa kirim lagi.
