# Fase 4A — Jadwal Kuliah, Pengumuman, Kalender Akademik, Beranda

Tanggal: 2026-12-15 · Status: menunggu persetujuan pengguna

## 1. Tujuan dan alasan
Mahasiswa dan dosen membuka SISDIK setiap hari untuk tahu *kuliah apa hari ini, ada kabar apa, dan agenda akademik terdekat*. Saat ini jadwal menempel ke MK (bukan kelas) dan tidak bisa diisi dari aplikasi, sementara pengumuman dan kalender belum ada. Fase 4A menjadikan Beranda pusat informasi harian.

Fase 4 dipecah (keputusan pengguna): **4A** = jadwal, pengumuman, kalender, Beranda; **4B** = profil diperluas, log aktivitas pribadi, log peringatan sistem admin.

## 2. Sasaran
1. **Jadwal per kelas** (MK × rombel × periode): admin prodi mengisi satu atau lebih slot hari/jam/ruang per kelas di prodinya. Server **menolak bentrok** ruang, dosen pengampu, atau rombel pada hari dan jam yang beririsan di periode yang sama.
2. **Pengumuman** bersasaran:
   - Admin jurusan → seluruh jurusan (opsional disaring: hanya mahasiswa / hanya dosen).
   - Admin prodi → prodinya, opsional disaring per angkatan atau rombel.
   - Dosen pengampu → kelas yang ia ampu.
   Judul + isi teks, opsional disematkan (pin) dan tanggal kedaluwarsa. Pembuat bisa mengubah/menghapus miliknya; admin jurusan dapat menghapus pengumuman siapa pun di jurusan, admin prodi di prodinya.
3. **Kalender akademik**: admin jurusan mengelola agenda per periode (judul, tanggal mulai–selesai, jenis `kuliah|uts|uas|libur|lainnya`, keterangan opsional). Semua pengguna melihatnya.
4. **Beranda baru** (mahasiswa & dosen): jadwal hari ini, pengumuman terbaru untuk dirinya (pin di atas), agenda kalender terdekat; tetap memuat tugas/IPK yang sudah ada. Admin melihat pengumuman yang ia buat dan agenda terdekat.
5. Detail kelas (mahasiswa & dosen) menampilkan jadwal kelas dan pengumuman kelas.

## 3. Bukan sasaran
- Notifikasi push / FCM (pengumuman hanya terlihat saat aplikasi dibuka).
- Lampiran file atau gambar di pengumuman.
- Import CSV jadwal (bisa menyusul).
- Penjadwalan otomatis / saran ruang kosong.
- Kalender per prodi (hanya tingkat jurusan).
- Profil, log aktivitas, log peringatan → Fase 4B.

## 4. Anti-sasaran (gagal walau "jalan")
- Pengguna melihat pengumuman yang bukan untuknya (mis. mahasiswa MI melihat pengumuman khusus TRPL 3A, atau mahasiswa yang sudah dikeluarkan dari kelas masih melihat pengumuman kelas itu).
- Dua kelas tersimpan di ruang yang sama pada jam yang beririsan, atau dosen/rombel dijadwalkan di dua tempat sekaligus.
- Admin prodi bisa mengubah jadwal atau pengumuman prodi lain.
- Beranda menjadi lambat karena satu permintaan per kartu.

## 5. Pendekatan
- **Jadwal**: tabel baru `class_schedules` menggantikan `course_schedules` (per MK, belum pernah diisi dari aplikasi dan kosong di seed). Pemeriksaan bentrok dilakukan di server dalam transaksi **dan** dijamin database dengan *exclusion constraint* (`btree_gist`) untuk ruang; bentrok dosen dan rombel diperiksa di service (melibatkan beberapa tabel). Alternatif "bentrok hanya peringatan" ditolak pengguna.
- **Pengumuman**: satu tabel dengan kolom sasaran (`scope department|study_program|class` + saringan opsional). Siapa melihat apa dihitung di query dari profil pengguna (prodi, angkatan, rombel, keanggotaan kelas aktif, pengampu). Alternatif tabel penerima per pengguna ditolak: berat untuk 150+ mahasiswa dan tidak mengikuti perubahan rombel.
- **Beranda**: satu endpoint ringkas per role (`GET /home`) agar Beranda cukup satu permintaan.

## 6. Desain

### 6.1 Data (migrasi 14)
- `CREATE EXTENSION btree_gist`.
- `class_schedules (id, class_id → classes ON DELETE CASCADE, day_of_week 1–7, start_time, end_time, room VARCHAR(30), created_at)`; CHECK `end_time > start_time`, jam 06:00–22:00. Kolom `academic_period_id` disalin dari kelas agar *exclusion constraint* `EXCLUDE USING gist (academic_period_id WITH =, room WITH =, day_of_week WITH =, tsrange/int4range jam WITH &&)` menolak ruang ganda. Ruang dinormalkan (trim, huruf besar).
- `DROP TABLE course_schedules`; kode yang membacanya beralih ke `class_schedules`. Down membuat ulang tabel lama (kosong).
- `announcements (id, author_id → users, scope department|study_program|class, department_id, study_program_id, class_id, audience all|students|lecturers, cohort_year NULL, class_group_id NULL, title VARCHAR(150), body TEXT ≤ 5.000, pinned BOOLEAN, expires_at TIMESTAMPTZ NULL, created_at, updated_at)`; CHECK sasaran konsisten dengan scope (mis. `class` ⇒ `class_id` terisi, saringan angkatan/rombel hanya untuk `study_program`).
- `academic_events (id, academic_period_id, title VARCHAR(150), kind kuliah|uts|uas|libur|lainnya, starts_on DATE, ends_on DATE, description VARCHAR(1000) NULL, created_by)`; CHECK `ends_on >= starts_on`.

### 6.2 Jadwal
- Admin prodi (dan jurusan) di **Detail kelas** admin: daftar slot + tambah/ubah/hapus (hari, jam mulai, jam selesai, ruang).
- Bentrok → 409 dengan kode dan kelas penyebab: `ROOM_CONFLICT`, `LECTURER_CONFLICT` (dosen pengampu mana pun dari kedua kelas sama), `CLASS_GROUP_CONFLICT`. Pesan contoh: *"Ruang A101 sudah dipakai TRPL302 TRPL 3A (Senin 08:00–09:40)."*
- Jadwal hanya untuk kelas periode aktif atau yang akan datang (periode lampau 400 `PERIOD_CLOSED`).
- Menambah dosen pengampu ke kelas yang sudah berjadwal juga dicek bentrok dosen.
- Mahasiswa/dosen: jadwal tampil di detail kelas (format yang sudah ada `Senin · 08:00–09:40 · A101`) dan di Beranda (hari ini, urut jam). Dosen juga punya **Jadwal Mingguan** (Senin–Sabtu) dari Kelas Saya.

### 6.3 Pengumuman
- Mahasiswa melihat: jurusan (audience all/students), prodinya (sesuai saringan angkatan/rombel bila ada), kelas yang ia ikuti saat ini (`removed_at IS NULL`).
- Dosen melihat: jurusan (all/lecturers), prodi dari kelas yang ia ampu periode aktif (audience all/lecturers), dan kelas yang ia ampu.
- Pengumuman kedaluwarsa tidak tampil di Beranda tetapi masih ada di daftar milik pembuat.
- Urutan: disematkan dulu, lalu terbaru. Daftar penuh berhalaman (20 per halaman).
- Layar: **Pengumuman** (daftar + detail), **Buat/Ubah pengumuman** (pilihan sasaran sesuai peran), tab pengumuman di detail kelas dosen.
- Audit: `ANNOUNCEMENT_CREATED/UPDATED/DELETED {scope, targetId}`.

### 6.4 Kalender akademik
- Admin jurusan: Kelola › Kalender Akademik (per periode) → tambah/ubah/hapus agenda.
- Semua pengguna: layar **Kalender** — daftar per bulan, warna/ikon per jenis; Beranda menampilkan agenda yang sedang berlangsung + 3 agenda berikutnya.
- Audit: `ACADEMIC_EVENT_CREATED/UPDATED/DELETED`.

### 6.5 Endpoint (ringkas)
- `GET /home` — per role: `{todaySchedule[], announcements[≤5], events[≤4], ...data Beranda lama}`.
- `GET|POST|PUT|DELETE /admin/classes/:classId/schedules[/:id]`.
- `GET /lecturer/schedule` (mingguan).
- `GET /announcements?page=` (untuk saya), `GET /announcements/mine`, `POST /announcements`, `PUT|DELETE /announcements/:id`.
- `GET /academic-events?periodId=`, `POST|PUT|DELETE /admin/academic-events[/:id]` (admin jurusan).

### 6.6 Keamanan
- Sasaran pengumuman divalidasi terhadap cakupan pembuat (admin prodi tidak bisa menulis untuk prodi lain → 404 + `ACCESS_DENIED`; dosen hanya kelas yang ia ampu).
- Isi pengumuman teks polos (tidak dirender sebagai HTML); tautan boleh dibuka lewat `url_launcher` bila diawali `https://`.
- Semua query sasaran parameterized; tes kebocoran lintas prodi/rombel/kelas wajib.

### 6.7 Data demo
- Jadwal tetap Senin–Jumat untuk semua kelas seed (TRPL 3A/3B, MI 3A) tanpa bentrok, tersebar sehingga setiap hari kerja ada kuliah untuk TRPL 3A (Beranda terisi saat demo hari kerja). Demo bentrok: admin mencoba memakai ruang yang sama → ditolak.
- Pengumuman: satu jurusan (disematkan), satu prodi TRPL khusus angkatan 2025, satu kelas TRPL301 TRPL 3A dari dosen.
- Kalender 2026/2027 Ganjil: perkuliahan, UTS, UAS, libur.

## 7. Pembagian kerja
Satu plan Fase 4A (perkiraan 6–7 task): migrasi + jadwal backend, pengumuman backend, kalender + `GET /home` backend, layar admin (jadwal, kalender), layar pengumuman, Beranda baru + jadwal mingguan dosen, seed + dokumen. Setiap task berhenti untuk commit oleh pengguna.

## 8. Batasan
- Tidak ada commit otomatis; tidak `dart format` file lama; DB `sisdik` diperbarui setelah izin pengguna.
- Satu-satunya dependensi baru: ekstensi PostgreSQL `btree_gist` (bawaan PostgreSQL, perlu hak `CREATE EXTENSION`).

## 9. Keputusan yang saya ambil (silakan dikoreksi)
- `course_schedules` dihapus dan diganti `class_schedules` (tabel lama kosong di seed dan tidak bisa diisi dari aplikasi).
- Hari kuliah Senin–Sabtu boleh, Minggu ditolak.
- Rentang jam beririsan = bentrok; jam selesai satu kelas sama dengan jam mulai kelas lain **tidak** bentrok.
- Dosen melihat pengumuman prodi dari kelas yang ia ampu (bukan dari `lecturers.department_id` saja).
- Pengumuman tanpa lampiran dan tanpa push notification.
- Kalender hanya tingkat jurusan, dikelola admin jurusan.
- Jadwal di Beranda memakai hari ini menurut zona waktu server (WIB).
