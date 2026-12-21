-- ==============================================================================
-- SKEMA DATABASE DEMO: KONEKSIBI (Kamus Isyarat BISINDO)
-- Proyek Supabase: isyarat_app
-- File ini BARU, dan TIDAK mengubah file supabase_schema.sql yang lama.
-- Versi GANTI NAMA BAHASA INDONESIA (18 Desember 2026, keputusan Azis):
-- semua nama tabel dan kolom bahasa Indonesia (profil, modul, isyarat,
-- soal_kuis, progres_isyarat_pengguna), supaya gampang dicari di
-- Supabase bila ditanya soal database. auth.users dan bucket storage
-- signs/avatars tidak diganti. Database yang sedang berjalan diganti
-- namanya dengan SQL_Ganti_Nama_Database.sql, BUKAN dengan menjalankan
-- file ini dari awal. File ini untuk database baru / acuan skema.
-- Versi REDESAIN (10 Desember 2026) + TANPA BOOKMARK (12 Desember 2026)
-- + PROGRES PER ISYARAT (17 Desember 2026)
-- + HAPUS 3 TABEL (17 Desember 2026, keputusan Azis)
-- + KUIS BAB MURNI (17 Desember 2026, keputusan Azis): soal HALO
-- dan TERIMA KASIH di modul Abjad diganti soal huruf D dan E;
-- baris lama keduanya di modul Abjad dihapus saat file ini
-- dijalankan ulang (soal Sapaan tidak disentuh):
-- 5 tabel, 43 isyarat, 45+ pelajaran (3 modul), 15 soal kuis. Tanpa
-- XP/level/streak/lencana/notifikasi/pengaturan/TTS/bookmark, dan
-- tanpa tabel lama user_progress, translation_history, quiz_results
-- (ketiganya dihapus — lihat PERINGATAN di bawah). Semua data aplikasi ada di database, bukan lagi ditulis
-- di dalam kode aplikasi.
-- ==============================================================================
--
-- CARA PAKAI (baca dulu, pelan-pelan):
-- 1. Buka dashboard Supabase proyek isyarat_app.
-- 2. Di kiri, klik "SQL Editor", lalu "New query".
-- 3. Tempel SELURUH isi file ini ke kotak query itu.
-- 4. Klik "Run". Tunggu sampai muncul "Success. No rows returned".
-- 5. Buka "Table Editor" dan cek 5 tabel: profil, modul, isyarat,
--    soal_kuis, progres_isyarat_pengguna.
--
-- FILE INI SUDAH DIJALANKAN Azis berkali-kali.
-- Versi ini WAJIB dijalankan ulang SATU KALI: membuat tabel
-- progres_isyarat_pengguna, memindahkan progres modul lama yang sudah
-- selesai jadi progres per isyarat (backfill, lihat bagian tabel 5
-- di bawah), lalu menghapus 3 tabel (user_progress,
-- translation_history, quiz_results) dan tabel bookmarks lama.
-- Aman dijalankan ulang dari keadaan apa pun: database 7 tabel lama,
-- 8 tabel, maupun yang sudah 5 tabel. Atau jalankan HANYA bagian
-- UPDATE LINK STORAGE di akhir file, supaya link lama diganti jadi link
-- Supabase Storage.

-- PERINGATAN REDESAIN (10 Desember 2026) — BACA DULU SEBELUM KLIK RUN:
-- Menjalankan ulang file ini MENGHAPUS data lama berikut (itu memang
-- tujuan perombakan ini, bukan kesalahan):
--   * tabel notifications, badges, user_badges, user_settings (beserta
--     semua isinya: template notifikasi, lencana, pengaturan),
--   * kolom level, xp, streak, progres di tabel profil lama (jadi XP,
--     level, streak, dan rekor lama hilang),
--   * fungsi tambah_xp, hitung_level_dari_xp, dan trigger
--     perbarui_level_profiles,
--   * tabel bookmarks beserta semua isinya (fitur bookmark dihapus
--     12 Desember 2026 atas keputusan Azis),
--   * tabel user_progress, translation_history, dan quiz_results
--     beserta semua isinya (dihapus 17 Desember 2026 atas keputusan
--     Azis: persen modul murni dari progres_isyarat_pengguna, riwayat
--     terjemahan tidak disimpan lagi, hasil kuis tidak disimpan lagi
--     — tidak ada status "sudah selesai hari ini" dan tidak ada
--     catatan skor lama). Backfill progres modul lama ke
--     progres_isyarat_pengguna berjalan SEBELUM user_progress dihapus,
--     jadi progres belajar tidak hilang.
-- Data lain (akun, modul, isyarat, soal kuis, progres per isyarat)
-- TIDAK dihapus. Seed di bawah memakai
-- ON CONFLICT DO NOTHING / DO UPDATE, jadi data yang sudah ada tidak
-- jadi ganda. Bagian lain file ini memakai CREATE TABLE IF NOT EXISTS
-- dan ADD COLUMN IF NOT EXISTS, jadi aman dijalankan ulang.

-- PRASYARAT REDESAIN: buat dulu bucket Storage publik bernama 'avatars'
-- di dashboard Supabase (Storage -> New bucket -> public, nama: avatars)
-- SEBELUM menjalankan file ini — foto profil diunggah ke bucket itu.
-- SQL tidak bisa membuat bucket. Kebijakan Storage untuk bucket 'avatars'
-- ada di bagian akhir file ini.
--
-- PERINGATAN:
-- Jangan pakai kunci SECRET Supabase di aplikasi Flutter. Kunci secret
-- cuma untuk server, bukan untuk aplikasi. Aplikasi cuma boleh pakai
-- Project URL dan kunci publishable, lewat --dart-define saat menjalankan
-- aplikasi. Jangan simpan kunci apa pun di file ini — file ini memang
-- tidak berisi URL, kunci, kata sandi, atau token apa pun.
--
-- VALIDASI BISINDO:
-- Deskripsi gerakan di bawah ini diambil dari docs/BISINDO_REFERENCE.md
-- dan dari seed di supabase_schema.sql yang lama. Semua deskripsi itu
-- masih "perlu validasi oleh guru Tuli / GERKATIN" sebelum dijadikan
-- patokan akhir. Isyarat yang belum ada deskripsi terverifikasi ditulis
-- "Perlu validasi oleh guru Tuli / GERKATIN" di kolom deskripsinya —
-- JANGAN dianggap sebagai fakta final, dan jangan dipakai untuk demo
-- sebagai gerakan yang sudah pasti benar.
-- ==============================================================================

-- ==============================================================================
-- REDESAIN (10 Desember 2026) + TANPA BOOKMARK (12 Desember 2026)
-- HAPUS GAMIFIKASI / NOTIFIKASI / PENGATURAN / BOOKMARK
-- Blok ini membersihkan database lama supaya cocok dengan aplikasi hasil
-- redesain. Dijalankan duluan, sebelum tabel dibuat ulang di bawah.
-- Aman dijalankan ulang: semua perintah pakai IF EXISTS.
-- ==============================================================================
drop table if exists public.notifications cascade;
drop table if exists public.user_badges cascade;
drop table if exists public.badges cascade;
drop table if exists public.user_settings cascade;
drop table if exists public.bookmarks cascade;
drop function if exists public.tambah_xp(integer);
drop trigger if exists perbarui_level_profiles on public.profil;
drop function if exists public.perbarui_level_profiles();
drop function if exists public.hitung_level_dari_xp(integer);
alter table public.profil drop column if exists level;
alter table public.profil drop column if exists xp;
alter table public.profil drop column if exists streak;
alter table public.profil drop column if exists progres;

-- ==============================================================================
-- 1. TABEL profil — data tiap pengguna
--    REDESAIN (10 Des 2026): kolom gamifikasi (level, xp, streak, progres)
--    DIHAPUS (lihat blok REDESAIN di atas). Kolom baru: foto_url, nomor_hp,
--    jenis_kelamin — untuk halaman Profil yang bisa diedit. Nama dan email tetap
--    ada seperti sebelumnya. Email hanya ditampilkan, tidak bisa diubah.
--    Tanpa kolom bio (Azis: "bio gausah").
-- ==============================================================================
create table if not exists public.profil (
  id_pengguna uuid references auth.users on delete cascade primary key,
  nama text not null,
  email text not null,
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.profil add column if not exists foto_url text;
alter table public.profil add column if not exists nomor_hp text;
alter table public.profil add column if not exists jenis_kelamin text;
-- foto_url: URL foto profil di Supabase Storage bucket "avatars" (publik).
--    Foto diunggah aplikasi ke <id pengguna>/avatar_<waktu>.<ekstensi>.
-- nomor_hp: nomor HP pengguna, bisa diisi/diubah di halaman Profil.
-- jenis_kelamin: jenis kelamin, 'Laki-laki' atau 'Perempuan', dipilih di halaman Profil.

-- Trigger: profile otomatis dibuat saat registrasi baru via Supabase Auth.
-- (Sama seperti di supabase_schema.sql yang lama.)
create or replace function public.buat_profil_pengguna_baru()
returns trigger as $$
begin
  insert into public.profil (id_pengguna, nama, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nama', 'Pengguna Isyarat'),
    new.email
  );
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.buat_profil_pengguna_baru();

-- ==============================================================================
-- 2. TABEL modul — modul belajar
--    Satu baris = satu modul (misal: Abjad BISINDO Dasar).
--    Kategori di database lama: 'Abjad', 'Angka', 'Percakapan'.
--    Modul "Sapaan & Ungkapan Sehari-hari" memakai kategori 'Percakapan'
--    supaya aplikasi lama tetap jalan. Di dokumen demo, kategori ini
--    disebut "Sapaan".
-- ==============================================================================
create table if not exists public.modul (
  id_modul uuid default gen_random_uuid() primary key,
  kategori text not null,
  judul text not null,
  urutan integer not null default 0,
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.modul add column if not exists deskripsi text;
alter table public.modul add column if not exists gambar_url text;
alter table public.modul add column if not exists video_url text;

-- ==============================================================================
-- 3. TABEL isyarat — tiap isyarat di Kamus dan di pelajaran
--    Satu baris = satu isyarat (misal: 'A', '1', 'HALO').
--    Kolom contoh_kalimat dan video_url ditambahkan ke tabel lama.
--    GAMBAR (gambar_url): untuk Abjad A-Z memakai 1 foto per huruf dari
--    dataset publik rhiosutoyo/Indonesian-Sign-Language-BISINDO-Hand-Sign-
--    Detection-Dataset di GitHub (lisensi MIT, 520 foto A-Z, DOI
--    10.1109/ICRAIE59459.2023.10468194). Foto-foto itu SUDAH DIUNGGAH
--    ke Supabase Storage bucket "signs" (publik) di proyek isyarat_app,
--    jadi gambar_url di bawah ini memakai URL Storage, bukan lagi URL
--    mentah GitHub. Contoh: .../signs/images/A.jpg
--    Untuk Angka 0-9 dan 6 sapaan (HALO, MAAF,
--    SELAMAT PAGI/SIANG/SORE/MALAM) TIDAK ADA foto publik yang bisa
--    dipakai sebagai URL langsung (dataset di atas hanya A-Z), jadi
--    gambar_url-nya NULL. Satu sapaan sudah ada gambarnya: TERIMA
--    KASIH memakai 1 frame dari videonya di Wikimedia Commons (lihat
--    bagian VIDEO ISYARAT di akhir file). Kolom gambar_url dibuat
--    boleh NULL (lihat ALTER di bawah) supaya baris itu tetap bisa
--    disimpan.
--    VIDEO (video_url): ADA untuk 27 isyarat — 26 huruf A-Z + TERIMA
--    KASIH, dari Wikimedia Commons (video .webm, lisensi CC BY-SA 4.0,
--    pembuat angphotorion, sudah dicek: HEAD 200 OK, video/webm).
--    Video-video itu SUDAH DIUNGGAH ke Supabase Storage bucket "signs"
--    (publik) di proyek isyarat_app, jadi video_url di bawah ini memakai
--    URL Storage, bukan lagi URL Wikimedia Commons. Lihat bagian VIDEO
--    ISYARAT di akhir file. Video untuk Angka 0-9 dan 8 sapaan lainnya
--    tetap NULL — sudah dicari, tidak ada video publik dengan URL
--    langsung (Kaggle dan Roboflow hanya bisa diunduh, perlu login/API
--    key). Jangan isi gambar/video dengan hasil generate AI.
--    CATATAN PENTING: foto/video itu sendiri TIDAK disimpan sebagai
--    file di dalam tabel database — tabel hanya menyimpan URL-nya.
--    File aslinya sekarang ada di Supabase Storage bucket "signs"
--    (publik) di proyek isyarat_app, dan URL Storage itulah yang
--    dipakai di bawah ini. Sumber aslinya tetap GitHub (foto A-Z)
--    dan Wikimedia Commons (video).
-- ==============================================================================
create table if not exists public.isyarat (
  id_isyarat uuid default gen_random_uuid() primary key,
  id_modul uuid references public.modul(id_modul) on delete set null,
  nama text not null,
  gambar_url text not null,
  deskripsi_gerakan text not null,
  kategori text default 'Umum',
  langkah_panduan jsonb,
  perhatian_khusus text,
  tipe_tangan text,
  arah_gerak text,
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.isyarat add column if not exists langkah_panduan jsonb;
alter table public.isyarat add column if not exists perhatian_khusus text;
alter table public.isyarat add column if not exists tipe_tangan text;
alter table public.isyarat add column if not exists arah_gerak text;
alter table public.isyarat add column if not exists contoh_kalimat text;
alter table public.isyarat add column if not exists video_url text;
-- Supaya Angka dan Sapaan (yang belum ada foto publiknya) bisa disimpan
-- dengan gambar_url NULL, bukan dipaksa isi alamat file yang tidak ada.
alter table public.isyarat alter column gambar_url drop not null;

-- ==============================================================================
-- 4. TABEL soal_kuis — bank soal kuis
--    Satu bank soal dipakai untuk kuis modul dan kuis harian, supaya
--    soalnya tidak diulang-ulang di dua tempat.
--    pilihan_jawaban: array JSON, contoh: ["A", "B", "C", "D"]
--    jawaban_benar: satu nilai dari pilihan_jawaban itu.
--    gambar_url: boleh kosong (NULL) sampai gambar isyarat soalnya ada.
-- ==============================================================================
create table if not exists public.soal_kuis (
  id_soal uuid default gen_random_uuid() primary key,
  id_modul uuid references public.modul(id_modul) on delete set null,
  modul text not null,
  pertanyaan text not null,
  pilihan_jawaban jsonb not null,
  jawaban_benar text not null,
  penjelasan text,
  gambar_url text,
  urutan integer not null default 0,
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 5. TABEL progres_isyarat_pengguna — progres per isyarat (17 Desember 2026)
--     Satu baris = satu pengguna + satu isyarat yang sudah ditandai
--     selesai di halaman pelajaran. Persen modul dihitung aplikasi
--     dari tabel ini: isyarat selesai / total isyarat modul x 100
--     (dibulatkan). Contoh: huruf A selesai dari 26 huruf = 4%.
--     Sebelumnya tombol "Tandai Selesai" di halaman satu huruf
--     langsung membuat seluruh modul 100% — itu yang diperbaiki.
--     Tabel ini satu-satunya sumber persen modul: tabel ringkasan
--     user_progress dihapus 17 Desember 2026.
-- ==============================================================================
create table if not exists public.progres_isyarat_pengguna (
  id_pengguna uuid references auth.users(id) on delete cascade not null,
  id_isyarat uuid references public.isyarat(id_isyarat) on delete cascade not null,
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null,
  primary key (id_pengguna, id_isyarat)
);

-- BACKFILL (17 Desember 2026): modul lama yang sudah selesai
-- (user_progress.selesai = true) dipindahkan jadi semua isyarat modul
-- itu selesai, supaya progres lama tidak hilang. Dijaga pengecekan
-- keberadaan tabel: kalau user_progress sudah terhapus (file ini
-- sudah pernah dijalankan versi 5 tabel), backfill dilewati tanpa
-- error. Aman dijalankan ulang: ON CONFLICT DO NOTHING, baris yang
-- sudah ada tidak digandakan.
do $$
begin
  if to_regclass('public.user_progress') is not null then
    insert into public.progres_isyarat_pengguna (id_pengguna, id_isyarat)
    select up.id_pengguna, s.id_isyarat
    from public.user_progress up
    join public.isyarat s on s.id_modul = up.id_modul
    where up.selesai = true
    on conflict (id_pengguna, id_isyarat) do nothing;
  end if;
end $$;

-- ==============================================================================
-- HAPUS 3 TABEL (17 Desember 2026, keputusan Azis)
-- Dijalankan SETELAH backfill di atas, supaya progres modul lama
-- sempat dipindahkan ke progres_isyarat_pengguna sebelum user_progress
-- dihapus. Aman dijalankan ulang: DROP TABLE IF EXISTS.
--   * user_progress — ringkasan turunan, persen murni dari
--     progres_isyarat_pengguna; tidak ada fungsi pengguna yang hilang.
--   * translation_history — riwayat terjemahan tidak disimpan lagi.
--   * quiz_results — hasil kuis tidak disimpan lagi; tidak ada
--     status "sudah selesai hari ini" dan tidak ada catatan skor.
-- Baris lesson "Kuis Harian" (id 44444444-...) dulu hanya target
-- foreign key quiz_results; sekarang tidak diperlukan, ikut dihapus.
-- ==============================================================================
drop table if exists public.user_progress cascade;
drop table if exists public.translation_history cascade;
drop table if exists public.quiz_results cascade;
delete from public.modul
where id_modul = '44444444-4444-4444-4444-444444444444';

-- ==============================================================================
-- INDEKS ANTI-DUPLIKAT (aman dijalankan ulang)
-- ==============================================================================
create unique index if not exists ux_modul_kategori_judul
  on public.modul (kategori, judul);
create unique index if not exists ux_isyarat_modul_nama
  on public.isyarat (id_modul, nama);
create unique index if not exists ux_soal_kuis_modul_pertanyaan
  on public.soal_kuis (modul, pertanyaan);

-- ==============================================================================
-- KEAMANAN: Row Level Security (RLS)
-- Aturan sederhana:
-- - profil, progres_isyarat_pengguna: pengguna cuma bisa baca/tulis
--   datanya sendiri.
-- - modul, isyarat, soal_kuis: semua pengguna yang sudah login bisa
--   membaca. Hanya pemilik database (lewat SQL Editor / service role)
--   yang bisa menambah atau mengubah isinya — aplikasi tidak menulis
--   langsung ke tabel ini.
-- Policy dibuat dengan pengecekan dulu, supaya file ini aman dijalankan
-- ulang tanpa error "policy already exists".
-- ==============================================================================
alter table public.profil enable row level security;
alter table public.modul enable row level security;
alter table public.isyarat enable row level security;
alter table public.soal_kuis enable row level security;
alter table public.progres_isyarat_pengguna enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profil' and policyname = 'Pengguna dapat membaca profil sendiri') then
    create policy "Pengguna dapat membaca profil sendiri"
      on public.profil for select using (auth.uid() = id_pengguna);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profil' and policyname = 'Pengguna dapat memperbarui profil sendiri') then
    create policy "Pengguna dapat memperbarui profil sendiri"
      on public.profil for update using (auth.uid() = id_pengguna);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profil' and policyname = 'Pengguna dapat menambah profil sendiri') then
    create policy "Pengguna dapat menambah profil sendiri"
      on public.profil for insert with check (auth.uid() = id_pengguna);
  end if;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'modul' and policyname = 'Materi dapat dibaca semua pengguna login') then
    create policy "Materi dapat dibaca semua pengguna login"
      on public.modul for select using (auth.role() = 'authenticated');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'isyarat' and policyname = 'Kamus dan isyarat dapat dibaca semua pengguna login') then
    create policy "Kamus dan isyarat dapat dibaca semua pengguna login"
      on public.isyarat for select using (auth.role() = 'authenticated');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'soal_kuis' and policyname = 'Soal kuis dapat dibaca semua pengguna login') then
    create policy "Soal kuis dapat dibaca semua pengguna login"
      on public.soal_kuis for select using (auth.role() = 'authenticated');
  end if;

end $$;

-- RLS untuk tabel progres_isyarat_pengguna (blok kedua, supaya aman
-- dijalankan ulang).
do $$
begin
  -- Progres per isyarat (17 Desember 2026): hanya pemiliknya yang
  -- boleh membaca, menambah (tandai selesai), dan menghapus
  -- (batalkan tanda selesai) barisnya sendiri.
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'progres_isyarat_pengguna' and policyname = 'Pengguna dapat membaca progres isyarat sendiri') then
    create policy "Pengguna dapat membaca progres isyarat sendiri"
      on public.progres_isyarat_pengguna for select using (auth.uid() = id_pengguna);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'progres_isyarat_pengguna' and policyname = 'Pengguna dapat menyimpan progres isyarat sendiri') then
    create policy "Pengguna dapat menyimpan progres isyarat sendiri"
      on public.progres_isyarat_pengguna for insert with check (auth.uid() = id_pengguna);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'progres_isyarat_pengguna' and policyname = 'Pengguna dapat menghapus progres isyarat sendiri') then
    create policy "Pengguna dapat menghapus progres isyarat sendiri"
      on public.progres_isyarat_pengguna for delete using (auth.uid() = id_pengguna);
  end if;

end $$;

-- ==============================================================================
-- SEED DATA AWAL — MODUL (tabel modul)
-- 3 modul untuk demo, id tetap sama seperti di supabase_schema.sql yang lama
--    supaya data isyarat yang sudah ada tetap terhubung. Baris lama
-- "Kuis Harian" (dulu target foreign key quiz_results) sudah dihapus
-- di bagian HAPUS 3 TABEL di atas.
-- ==============================================================================
insert into public.modul (id_modul, kategori, judul, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Abjad BISINDO Dasar (A - Z)', 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka Dasar (0 - 9)', 2),
  ('33333333-3333-3333-3333-333333333333', 'Percakapan', 'Sapaan & Ungkapan Sehari-hari', 3)
on conflict (id_modul) do nothing;

-- Perluas judul modul lama ke cakupan penuh (A-Z dan 0-9). Aman dijalankan
-- ulang; kalau judulnya sudah baru, update ini tidak mengubah apa-apa.
update public.modul set judul = 'Abjad BISINDO Dasar (A - Z)' where id_modul = '11111111-1111-1111-1111-111111111111';
update public.modul set judul = 'Angka Dasar (0 - 9)' where id_modul = '22222222-2222-2222-2222-222222222222';

-- ==============================================================================
-- SEED DATA AWAL — ISYARAT (tabel isyarat)
-- 19 isyarat: Abjad A-E (5), Angka 1-5 (5), Sapaan (9).
-- A, B, C, 1, HALO, dan TERIMA KASIH memakai deskripsi dan langkah yang
-- sama persis seperti seed di supabase_schema.sql yang lama (sudah sesuai
-- docs/BISINDO_REFERENCE.md, tetap perlu validasi guru Tuli).
-- D, E, 2, 3, 4, 5, MAAF, SELAMAT PAGI/SIANG/SORE/MALAM:
-- deskripsinya ditulis "Perlu validasi oleh guru Tuli / GERKATIN", atau
-- memakai deskripsi singkat dari referensi dengan catatan belum
-- terverifikasi. Jangan pakai deskripsi ini sebagai patokan akhir.
-- contoh_kalimat hanya diisi kalau ada di referensi; kalau tidak ada,
-- kolomnya dikosongkan (NULL), bukan dikarang.
-- ==============================================================================
insert into public.isyarat (id_modul, nama, gambar_url, deskripsi_gerakan, kategori, langkah_panduan, perhatian_khusus, tipe_tangan, arah_gerak, contoh_kalimat) values
  ('11111111-1111-1111-1111-111111111111', 'A', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/A.jpg', 'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Kepalkan kedua tangan setinggi dada secara sejajar menghadap ke depan."},{"stepNumber":2,"title":"Bentuk Huruf A","description":"Satukan kedua ujung ibu jari (jempol) ke arah atas sehingga membentuk segitiga huruf A khas BISINDO."},{"stepNumber":3,"title":"Kerapian Gerak","description":"Pastikan jari-jemari lainnya tetap mengepal rapi dan posisi tangan tidak menutupi wajah."}]',
   'BISINDO umumnya menggunakan dua tangan untuk abjad A. Pastikan kedua ujung jempol bertemu presisi tanpa bergetar. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Depan Dada, Satukan Jempol ke Atas', null),
  ('11111111-1111-1111-1111-111111111111', 'B', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/B.jpg', 'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Angkat tangan dominan setinggi dada dengan telapak tangan menghadap ke depan."},{"stepNumber":2,"title":"Susunan Jari","description":"Rapatkan dan tegakkan empat jari (telunjuk hingga kelingking) lurus ke atas."},{"stepNumber":3,"title":"Tekuk Ibu Jari","description":"Tekuk ibu jari melintang di depan telapak tangan tanpa menutupi pangkal empat jari lainnya."}]',
   'Ibu jari ditekuk rapi di depan telapak tangan. Jaga keempat jari tetap lurus dan tidak renggang. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Tangan Tegak Menghadap Depan', null),
  ('11111111-1111-1111-1111-111111111111', 'C', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/C.jpg', 'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Posisikan tangan dominan di depan dada menghadap sedikit menyamping."},{"stepNumber":2,"title":"Membentuk Huruf C","description":"Lengkungkan keempat jari dan ibu jari saling berhadapan menyerupai huruf C."},{"stepNumber":3,"title":"Kelengkungan Presisi","description":"Pastikan celah lengkungan terlihat jelas oleh lawan bicara."}]',
   'Bentuk kurva harus cukup lebar sehingga menyerupai setengah lingkaran yang terbaca jelas. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Lengkungan Telapak Menghadap Depan', null),
  ('11111111-1111-1111-1111-111111111111', 'D', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/D.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Abjad',
   '[]',
   'Referensi hanya punya panduan web satu tangan (telunjuk ke atas, jari lain mengepal, jempol masuk) — itu BUKAN patokan BISINDO dua tangan. Jangan pakai deskripsi ini sebagai patokan akhir.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'E', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/E.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Abjad',
   '[]',
   'Referensi: jari melengkung ke dalam, ujung jari menyentuh jempol, seperti kepalan longgar. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '1', NULL, 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.', 'Angka',
   '[{"stepNumber":1,"title":"Kepalkan Jari","description":"Kepalkan seluruh jari tangan dominan di depan dada."},{"stepNumber":2,"title":"Tegakkan Telunjuk","description":"Tegakkan satu jari telunjuk lurus ke atas dengan punggung tangan menghadap ke depan."},{"stepNumber":3,"title":"Kunci Jempol","description":"Pastikan ibu jari mengunci jari-jari lain yang tertekuk agar posisi tangan kokoh."}]',
   'Jangan miringkan telunjuk; posisikan tegak lurus agar tidak tertukar dengan angka atau isyarat lain. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Depan Dada Mengarah ke Atas', null),
  ('22222222-2222-2222-2222-222222222222', '2', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: dua jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '3', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: tiga jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '4', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: empat jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '5', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: telapak terbuka. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'HALO', NULL, 'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.', 'Sapaan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Angkat tangan dominan terbuka di samping pelipis atau dahi dengan telapak menghadap ke depan."},{"stepNumber":2,"title":"Lambaian Ramah","description":"Lambaikan telapak tangan ke sisi luar kanan perlahan 1-2 kali secara santai."},{"stepNumber":3,"title":"Ekspresi Kontak Mata","description":"Jaga kontak mata langsung dan tampilkan senyuman hangat menyapa."}]',
   'Gerakan lambaian tidak perlu terlalu lebar; cukup gerakan pergelangan tangan yang luwes disertai kontak mata ramah. Perlu validasi oleh guru Tuli / GERKATIN — posisi bahu dan pelipis beda, harus dicek.', 'Tangan Dominan', 'Samping Pelipis Melambai ke Kanan', null),
  ('33333333-3333-3333-3333-333333333333', 'TERIMA KASIH', NULL, 'Sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.', 'Sapaan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Buka telapak tangan datar dengan jari-jari rapat menghadap ke dalam. Dekatkan ujung jari ke area dagu tanpa menekan keras."},{"stepNumber":2,"title":"Gerakan Mengayun","description":"Gerakkan telapak tangan ke arah depan bawah secara lembut dan rileks, mengarah ke hadapan lawan bicara."},{"stepNumber":3,"title":"Ekspresi Wajah & Sentuhan","description":"Sertakan senyuman ramah dan sedikit anggukan kepala santun. Ekspresi wajah adalah unsur gramatikal penting dalam BISINDO."}]',
   'Gunakan satu tangan dominan secara wajar dan rileks. Menggunakan dua tangan umumnya memberi penekanan formal yang jarang dipakai dalam obrolan sehari-hari. Perlu validasi oleh guru Tuli / GERKATIN.', 'Tangan Dominan', 'Depan Dagu Mengayun ke Depan Bawah', 'SAYA TERIMA KASIH KAMU BANTU'),
  ('33333333-3333-3333-3333-333333333333', 'MAAF', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Referensi: genggam tangan, letakkan di dada, putar perlahan. Status: belum terverifikasi, jangan pakai dulu. Perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT PAGI', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT SIANG', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT SORE', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT MALAM', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null)
on conflict (id_modul, nama) do update set
  gambar_url = excluded.gambar_url,
  deskripsi_gerakan = excluded.deskripsi_gerakan,
  kategori = excluded.kategori,
  langkah_panduan = excluded.langkah_panduan,
  perhatian_khusus = excluded.perhatian_khusus,
  tipe_tangan = excluded.tipe_tangan,
  arah_gerak = excluded.arah_gerak,
  contoh_kalimat = excluded.contoh_kalimat;

-- Catatan: ON CONFLICT di atas menimpa baris lama A, B, C, 1, HALO, dan
-- TERIMA KASIH dengan nilai yang SAMA PERSIS seperti seed lama, jadi
-- data yang sudah ada di isyarat_app tidak berubah isinya. Baris baru
-- (D, E, 2, 3, 4, 5, dan sapaan lainnya) ditambahkan.

-- ==============================================================================
-- SEED DATA AWAL — SOAL KUIS (tabel soal_kuis)
-- 5 soal untuk modul Abjad, semuanya soal huruf (keputusan Azis
-- 17 Desember 2026: soal HALO dan TERIMA KASIH yang dulu ada di
-- modul ini diganti soal huruf D dan E, supaya kuis bab Abjad
-- murni huruf). Soal A, B, C memakai deskripsi gerakan yang sudah
-- ada di seed isyarat di atas; soal D dan E berbasis gambar isyarat
-- dari tabel isyarat (gambar_url soal tetap NULL, aplikasi mengambil
-- gambar dari isyarat) karena deskripsi gerakan D dan E belum
-- tervalidasi — jangan karang deskripsi baru. Jangan pakai gambar
-- hasil generate AI.
-- ==============================================================================
-- Bersihkan soal lama modul Abjad yang bukan huruf (HALO dan
-- TERIMA KASIH) dari database yang sudah terisi. Soal HALO dan
-- TERIMA KASIH di modul Sapaan TIDAK disentuh. Aman dijalankan
-- ulang: sesudah bersih, perintah ini tidak menghapus apa-apa.
delete from public.soal_kuis
where id_modul = '11111111-1111-1111-1111-111111111111'
  and jawaban_benar in ('HALO', 'TERIMA KASIH');

insert into public.soal_kuis (id_modul, modul, pertanyaan, pilihan_jawaban, jawaban_benar, penjelasan, gambar_url, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan mengepalkan kedua tangan dan menyatukan kedua ujung jempol ke atas membentuk segitiga?', '["A", "B", "C", "D"]', 'A', 'Huruf A memakai dua tangan, kedua ujung jempol bertemu ke atas membentuk segitiga. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan membuka empat jari tangan kanan ke atas dan menekuk jempol menyentuh telapak tangan?', '["A", "B", "C", "D"]', 'B', 'Huruf B: empat jari tegak ke atas, jempol ditekuk menyentuh telapak tangan. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan melengkungkan telapak tangan kanan menyerupai huruf C ke arah depan?', '["A", "B", "C", "D"]', 'C', 'Huruf C: telapak tangan melengkung seperti huruf C. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Perhatikan gambar isyarat huruf ini. Huruf BISINDO apa yang ditunjukkan?', '["C", "D", "E", "F"]', 'D', 'Huruf D. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Lihat gambar bentuk tangan ini. Huruf BISINDO apa yang ditunjukkan?', '["D", "E", "F", "G"]', 'E', 'Huruf E. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 5)
on conflict (modul, pertanyaan) do nothing;


-- ==============================================================================
-- SEED TAMBAHAN — ISYARAT BARU (26 isyarat, total jadi 43)
-- Abjad F-Z (21), Angka 0, 6, 7, 8, 9 (5).
-- Sumber deskripsi: docs/BISINDO_REFERENCE.md.
-- Satu/dua tangan mengikuti referensi (Rohmah Ageng Mursita 2015).
-- Deskripsi panduan web satu tangan BUKAN patokan BISINDO dua tangan,
-- jadi untuk huruf dua tangan deskripsinya selalu diawali
-- "Perlu validasi oleh guru Tuli / GERKATIN" dan dicatat sumber
-- panduan web-nya. Untuk huruf satu tangan, deskripsi referensi
-- ditulis apa adanya, tetap dengan status perlu validasi.
-- JANGAN pakai deskripsi ini sebagai patokan akhir sebelum dicek
-- ke pengajar Tuli / GERKATIN.
-- Baris lama (A, B, C, 1, HALO, TERIMA KASIH) TIDAK diubah di sini.
-- ==============================================================================
insert into public.isyarat (id_modul, nama, gambar_url, deskripsi_gerakan, kategori, langkah_panduan, perhatian_khusus, tipe_tangan, arah_gerak, contoh_kalimat) values
  ('11111111-1111-1111-1111-111111111111', 'F', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/F.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol dan telunjuk membentuk lingkaran, jari lain ke atas. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf F memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'G', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/G.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk lurus ke depan, jempol ke samping, bentuk L. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf G memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'H', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/H.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk dan jari tengah ke depan, rapat, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf H memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'I', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/I.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: kelingking ke atas, jari lain mengepal, jempol masuk.', 'Abjad', '[]', 'Huruf I memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'J', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/J.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: seperti I, tapi kelingking bergerak membentuk huruf J.', 'Abjad', '[]', 'Huruf J memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'K', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/K.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: kepal, telunjuk dan jari tengah ke atas bentuk V. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf K memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'L', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/L.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk ke atas, jempol ke samping, bentuk L.', 'Abjad', '[]', 'Huruf L memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'M', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/M.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: tiga jari (telunjuk, tengah, manis) ke atas, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf M memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'N', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/N.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: dua jari (telunjuk, tengah) ke atas, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf N memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'O', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/O.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: tangan membentuk huruf O.', 'Abjad', '[]', 'Huruf O memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'P', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/P.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: seperti K, tapi tangan mengarah ke bawah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf P memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Q', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Q.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: seperti G, tapi tangan mengarah ke bawah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf Q memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'R', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/R.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah disilangkan.', 'Abjad', '[]', 'Huruf R memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'S', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/S.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: kepal, jempol di depan jari. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf S memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'T', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/T.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol diselipkan di antara telunjuk dan jari tengah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf T memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'U', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/U.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah ke atas, rapat.', 'Abjad', '[]', 'Huruf U memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'V', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/V.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah ke atas, membuka bentuk V.', 'Abjad', '[]', 'Huruf V memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'W', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/W.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk, tengah, manis ke atas, terpisah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf W memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'X', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/X.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk melengkung seperti kait. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf X memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Y', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Y.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol dan kelingking ke luar. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf Y memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Z', 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Z.jpg', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk menggambar huruf Z di udara.', 'Abjad', '[]', 'Huruf Z memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '0', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka', '[]', 'Angka 0 belum ada deskripsi yang terverifikasi di referensi. Jangan pakai dulu sampai dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '6', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): jempol + lima jari.', 'Angka', '[]', 'Angka 6 menurut referensi memakai jempol ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '7', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): dua jari satu tangan + lima jari tangan lain.', 'Angka', '[]', 'Angka 7 menurut referensi memakai dua tangan. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '8', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): tiga jari + lima jari.', 'Angka', '[]', 'Angka 8 menurut referensi memakai tiga jari ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '9', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): empat jari + lima jari.', 'Angka', '[]', 'Angka 9 menurut referensi memakai empat jari ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null)
on conflict (id_modul, nama) do nothing;

-- ==============================================================================
-- SEED TAMBAHAN — SOAL KUIS (10 soal, total jadi 15)
-- 5 soal Angka + 5 soal Sapaan. Soal Sapaan hanya memakai HALO dan
-- TERIMA KASIH, karena dua isyarat itu yang deskripsinya ada di referensi.
-- MAAF dan SELAMAT PAGI/SIANG/SORE/MALAM tidak
-- dijadikan soal — deskripsinya belum terverifikasi, jadi soalnya
-- akan mengarang gerakan yang belum pasti benar.
-- ==============================================================================
insert into public.soal_kuis (id_modul, modul, pertanyaan, pilihan_jawaban, jawaban_benar, penjelasan, gambar_url, urutan) values
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan menegakkan jari telunjuk ke atas dan jari lainnya mengepal?', '["1", "2", "3", "5"]', '1', 'Angka 1: telunjuk tegak ke atas, jari lain mengepal. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan dua jari?', '["1", "2", "3", "5"]', '2', 'Angka 2: dua jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan telapak terbuka?', '["1", "3", "4", "5"]', '5', 'Angka 5: telapak terbuka, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan jempol ditambah lima jari?', '["5", "6", "7", "9"]', '6', 'Angka 6: jempol + lima jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan empat jari ditambah lima jari?', '["6", "7", "8", "9"]', '9', 'Angka 9: empat jari + lima jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 5),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dibentuk dengan membuka telapak tangan di dekat pelipis lalu melambaikan perlahan ke kanan?', '["HALO", "TERIMA KASIH", "MAAF", "SELAMAT PAGI"]', 'HALO', 'HALO: tangan terbuka di dekat pelipis, lambaikan perlahan ke kanan dengan senyuman. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dibentuk dengan menyentuhkan ujung jari tangan kanan ke dagu lalu menggerakkan tangan mendatar ke depan?', '["HALO", "TERIMA KASIH", "MAAF", "SELAMAT PAGI"]', 'TERIMA KASIH', 'TERIMA KASIH: ujung jari menyentuh dagu, lalu tangan bergerak mendatar ke depan dengan ramah. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dipakai untuk menyapa orang yang baru bertemu?', '["HALO", "TERIMA KASIH", "MAAF", "SELAMAT PAGI"]', 'HALO', 'HALO adalah isyarat untuk menyapa. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dipakai untuk mengucapkan terima kasih setelah dibantu?', '["HALO", "TERIMA KASIH", "MAAF", "SELAMAT PAGI"]', 'TERIMA KASIH', 'TERIMA KASIH adalah isyarat untuk mengucapkan terima kasih. Contoh kalimat di database: "SAYA TERIMA KASIH KAMU BANTU". Perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Di mana posisi awal tangan untuk isyarat HALO?', '["Di dekat pelipis", "Di dekat dagu", "Di depan dada", "Di atas kepala"]', 'Di dekat pelipis', 'HALO: tangan terbuka di dekat pelipis, lalu dilambaikan perlahan ke kanan. Perlu validasi oleh guru Tuli / GERKATIN.', null, 5)
on conflict (modul, pertanyaan) do nothing;

-- Tambahan 18 Desember 2026 (keputusan Azis): 10 soal Sapaan berbasis
-- gambar untuk MAAF, SELAMAT PAGI, APA, BAGAIMANA, SIAPA, DIMANA,
-- KAPAN, SAYA, KAMU, TEMAN. Gambar diambil aplikasi dari tabel
-- isyarat berdasarkan jawaban_benar. Total soal Sapaan jadi 15 baris
-- (kuis menampilkan 12, satu soal per kata).
insert into public.soal_kuis (id_modul, modul, pertanyaan, pilihan_jawaban, jawaban_benar, penjelasan, gambar_url, urutan) values
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Perhatikan gambar isyarat ini. Kata sapaan apa yang ditunjukkan?', '["MAAF", "HALO", "TERIMA KASIH", "SELAMAT PAGI"]', 'MAAF', 'Isyarat pada gambar adalah MAAF. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 6),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Lihat gambar gerakan tangan ini. Isyarat sapaan apa ini?', '["SELAMAT MALAM", "SELAMAT PAGI", "SELAMAT SORE", "HALO"]', 'SELAMAT PAGI', 'Isyarat pada gambar adalah SELAMAT PAGI. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 7),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Gambar ini menunjukkan isyarat kata tanya apa?', '["APA", "SIAPA", "KAPAN", "DIMANA"]', 'APA', 'Isyarat pada gambar adalah APA. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 8),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Perhatikan gambar ini baik-baik. Isyaratnya berarti apa?', '["BERAPA", "MENGAPA", "BAGAIMANA", "KAPAN"]', 'BAGAIMANA', 'Isyarat pada gambar adalah BAGAIMANA. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 9),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat pada gambar ini dipakai untuk menanyakan apa?', '["SIAPA", "APA", "DIMANA", "BERAPA"]', 'SIAPA', 'Isyarat pada gambar adalah SIAPA. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 10),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Lihat gambar isyarat ini. Kata apa yang sedang diperagakan?', '["KAPAN", "DIMANA", "SIAPA", "MENGAPA"]', 'DIMANA', 'Isyarat pada gambar adalah DIMANA. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 11),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Gambar gerakan ini adalah isyarat untuk kata apa?', '["APA", "BERAPA", "KAPAN", "BAGAIMANA"]', 'KAPAN', 'Isyarat pada gambar adalah KAPAN. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 12),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Perhatikan gambar ini. Isyarat kata ganti apa yang ditunjukkan?', '["KAMU", "SAYA", "TEMAN", "KELUARGA"]', 'SAYA', 'Isyarat pada gambar adalah SAYA. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 13),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat pada gambar ini artinya apa?', '["SAYA", "TEMAN", "KAMU", "BAIK"]', 'KAMU', 'Isyarat pada gambar adalah KAMU. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 14),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Lihat gambar ini. Kata sapaan apa yang diperagakan?', '["KELUARGA", "SENANG", "TULI", "TEMAN"]', 'TEMAN', 'Isyarat pada gambar adalah TEMAN. Deskripsi gerakannya perlu validasi oleh guru Tuli / GERKATIN.', null, 15)
on conflict (modul, pertanyaan) do nothing;



-- ==============================================================================
-- VIDEO ISYARAT (video_url) — dari Wikimedia Commons
--    Sumber: Wikimedia Commons, file "<huruf> dalam BISINDO.webm" dan
--    "Terima kasih dalam BISINDO.webm", pembuat angphotorion, lisensi
--    CC BY-SA 4.0. Deskripsi file di Commons: "Abjad A dalam Bahasa
--    Isyarat Indonesia" dan "Visualisasi kata terima kasih dalam Bahasa
--    Isyarat Indonesia" — jadi ini video isyarat BISINDO yang benar,
--    bukan SIBI dan bukan ASL.
--    Semua 27 video di bawah ini SUMBERNYA dari Wikimedia Commons
--    (imageinfo: mime video/webm, ukuran 350-627 KB per video) dan
--    3 di antaranya dicek lagi dengan HEAD request: 200 OK,
--    video/webm (A, Z, dan Terima kasih). Tapi URL-nya di bawah ini
--    SUDAH DIGANTI jadi URL Supabase Storage bucket "signs" (publik),
--    karena 27 video itu sudah diunggah ke Storage. Jadi aplikasi
--    memutar video dari Storage, bukan lagi dari Wikimedia Commons.
--    Foto/video itu sendiri TIDAK disimpan sebagai file di dalam tabel
--    database — tabel hanya menyimpan URL-nya. File aslinya sekarang
--    ada di Supabase Storage bucket "signs" di proyek isyarat_app.
--    Yang ADA videonya: 26 huruf A-Z + TERIMA KASIH (27 video).
--    Yang TIDAK ADA video publiknya (sudah dicari 4 Des 2026):
--    Angka 0-9, HALO, MAAF, SELAMAT PAGI,
--    SELAMAT SIANG, SELAMAT SORE, SELAMAT MALAM. Sumber yang sudah
--    dicari dan TIDAK bisa dipakai sebagai URL langsung:
--    - Dataset Kaggle BISINDO Jawa Barat (ihsanfadil/deteksi-
--      bisindo-jabar, 13.927 gambar, angka 1-9 + kata tanya + hari
--      + keluarga, kerja sama GERKATIN Bogor) — hanya bisa diunduh,
--      perlu login Kaggle, tidak ada URL per gambar.
--    - Dataset WL-BISINDO di Kaggle (glennleonali/wl-bisindo, 1.600
--      video, 32 isyarat, termasuk Maaf, Terima kasih, Pagi, Siang,
--      Sore, Malam) — hanya bisa diunduh (2,16 GB), tidak ada URL
--      per video. Hugging Face sigawari/wl-bisindo-10class hanya
--      berisi file .npy (landmark), tidak ada video/gambar.
--    - Dataset Roboflow (BISINDO Number, 203-300 gambar angka;
--      BISINDO Sign Language, 1.350-8.743 gambar) — perlu API key,
--      tidak ada URL gambar langsung.
--    - Instagram @ber.isyarat (angka 1-10) — Reel, tidak ada URL
--      gambar langsung. Situs GERKATIN — tidak ada pustaka media
--      isyarat. Mendeley BISINDO Alphabet — hanya A-Z.
--    Jadi video_url isyarat-isyarat itu tetap NULL. Jangan isi
--    dengan URL karangan, screenshot Instagram/YouTube, atau video
--    hasil generate AI.
--    GAMBAR TERIMA KASIH: gambar_url TERIMA KASIH diisi dengan 1
--    frame (gambar diam, 330px JPG) dari video Wikimedia Commons
--    di atas — itu frame asli dari video isyarat TERIMA KASIH,
--    bukan gambar hasil AI. Huruf A-Z tetap memakai foto dataset
--    rhiosutoyo sebagai gambar_url.
--    UPDATE di bawah ini diletakkan SESUDAH semua seed signs, dan
--    aman dijalankan ulang: seed tidak menyentuh video_url, dan
--    UPDATE ini mengisi lagi gambar_url TERIMA KASIH setiap kali
--    file dijalankan.
-- ==============================================================================
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/A.webm' where nama = 'A';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/B.webm' where nama = 'B';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/C.webm' where nama = 'C';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/D.webm' where nama = 'D';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/E.webm' where nama = 'E';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/F.webm' where nama = 'F';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/G.webm' where nama = 'G';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/H.webm' where nama = 'H';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/I.webm' where nama = 'I';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/J.webm' where nama = 'J';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/K.webm' where nama = 'K';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/L.webm' where nama = 'L';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/M.webm' where nama = 'M';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/N.webm' where nama = 'N';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/O.webm' where nama = 'O';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/P.webm' where nama = 'P';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Q.webm' where nama = 'Q';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/R.webm' where nama = 'R';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/S.webm' where nama = 'S';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/T.webm' where nama = 'T';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/U.webm' where nama = 'U';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/V.webm' where nama = 'V';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/W.webm' where nama = 'W';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/X.webm' where nama = 'X';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Y.webm' where nama = 'Y';
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Z.webm' where nama = 'Z';
-- PERBAIKAN RONDE 4 (item 4): sebelumnya tertulis 'TERIMA KASIH.webm'
-- (pakai spasi), padahal nama file asli di bucket Storage signs/videos/
-- adalah 'TERIMA_KASIH.webm' (garis bawah) — dibuktikan dari file yang
-- diunggah. URL pakai spasi tidak pernah bisa dimuat pemutar video,
-- jadi video TERIMA KASIH di detail Kamus diam di gambar diam.
-- Sekarang diselaraskan dengan nama objek asli (dan dengan bagian
-- UPDATE LINK STORAGE di bawah, yang sudah pakai garis bawah), supaya
-- menjalankan ulang file ini tidak membalikkannya lagi.
update public.isyarat set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/TERIMA_KASIH.webm' where nama = 'TERIMA KASIH';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/TERIMA_KASIH.jpg' where nama = 'TERIMA KASIH';

-- ==============================================================================
-- UPDATE LINK STORAGE — ganti link gambar/video lama jadi link Supabase Storage
--
-- CARA PAKAI BAGIAN INI (baca dulu, pelan-pelan):
-- Azis SUDAH menjalankan file ini sekali di SQL Editor proyek isyarat_app
-- (hasil: "Success. No rows returned"). Waktu itu, gambar_url dan video_url
-- di tabel signs masih memakai link luar: foto A-Z dari GitHub dan video
-- dari Wikimedia Commons. Sesudah itu, 54 file media (27 gambar + 27 video)
-- SUDAH DIUNGGAH ke Supabase Storage bucket "signs" (publik) di proyek
-- isyarat_app, jadi sekarang link-nya diganti jadi link Storage supaya semua
-- foto dan video itu benar-benar ada di database Azis sendiri.
--
-- Kalau file ini dijalankan ULANG dari awal, bagian ini ikut jalan dan link-nya
-- ikut terganti — itu sudah cukup. Tapi kalau tidak mau menjalankan seluruh
-- file lagi, jalankan HANYA bagian ini saja di SQL Editor (salin dari baris
-- "-- UPDATE LINK STORAGE" ini sampai sebelum "-- SELESAI."), lalu klik Run.
-- Perintah UPDATE di bawah ini aman dijalankan ulang: hanya mengganti
-- gambar_url dan video_url untuk 27 isyarat yang punya gambar/video, tidak
-- menghapus baris apa pun. Isyarat yang gambar/video-nya masih NULL
-- (Angka 0-9 dan 8 sapaan lain) TIDAK disentuh di sini, tetap NULL.
-- Nama kolom yang dipakai di sini adalah "nama" — itu nama kolom isyarat
-- di tabel isyarat di file ini, bukan tebakan.
-- ==============================================================================
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/A.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/A.webm' where nama = 'A';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/B.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/B.webm' where nama = 'B';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/C.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/C.webm' where nama = 'C';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/D.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/D.webm' where nama = 'D';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/E.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/E.webm' where nama = 'E';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/F.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/F.webm' where nama = 'F';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/G.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/G.webm' where nama = 'G';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/H.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/H.webm' where nama = 'H';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/I.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/I.webm' where nama = 'I';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/J.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/J.webm' where nama = 'J';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/K.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/K.webm' where nama = 'K';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/L.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/L.webm' where nama = 'L';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/M.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/M.webm' where nama = 'M';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/N.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/N.webm' where nama = 'N';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/O.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/O.webm' where nama = 'O';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/P.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/P.webm' where nama = 'P';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Q.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Q.webm' where nama = 'Q';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/R.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/R.webm' where nama = 'R';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/S.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/S.webm' where nama = 'S';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/T.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/T.webm' where nama = 'T';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/U.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/U.webm' where nama = 'U';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/V.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/V.webm' where nama = 'V';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/W.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/W.webm' where nama = 'W';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/X.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/X.webm' where nama = 'X';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Y.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Y.webm' where nama = 'Y';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Z.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Z.webm' where nama = 'Z';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/TERIMA_KASIH.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/TERIMA_KASIH.webm' where nama = 'TERIMA KASIH';
-- ==============================================================================

-- =============================================================================
-- MEDIA ANGKA DAN SAPAAN — gambar_url dan video_url dari Storage
-- Angka 0-9: video dari BISINDO Video Dataset (Mendeley, Tito
-- Sugiharto, DOI 10.17632/f33k9w86wr, CC BY 4.0); angka 0 dipotong
-- dari ejaan tahun 2-0-2-3 di Introductory.mp4. HALO dan SELAMAT
-- PAGI/SIANG/SORE/MALAM: dataset BISINDO 40 Kata mp4 (Kaggle, Anggi
-- Yohanes Pardede, MIT). MAAF: WL-BISINDO (Kaggle, CC BY-NC 4.0,
-- HANYA non-komersial, varian Banten). Semua gerakan perlu validasi
-- guru Tuli / GERKATIN. SAMA-SAMA dan TOLONG DIHAPUS dari aplikasi
-- 18 Des 2026 (keputusan Azis: tidak ada media berlisensi, supaya
-- tidak mengotori Kamus Sapaan). Aman dijalankan ulang.
-- =============================================================================
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/0.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/0.webm' where nama = '0' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/1.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/1.webm' where nama = '1' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/2.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/2.webm' where nama = '2' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/3.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/3.webm' where nama = '3' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/4.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/4.webm' where nama = '4' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/5.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/5.webm' where nama = '5' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/6.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/6.webm' where nama = '6' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/7.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/7.webm' where nama = '7' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/8.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/8.webm' where nama = '8' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/9.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/9.webm' where nama = '9' and kategori = 'Angka';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/HALO.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/HALO.webm' where nama = 'HALO' and kategori = 'Sapaan';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/SELAMAT_PAGI.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/SELAMAT_PAGI.webm' where nama = 'SELAMAT PAGI' and kategori = 'Sapaan';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/SELAMAT_SIANG.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/SELAMAT_SIANG.webm' where nama = 'SELAMAT SIANG' and kategori = 'Sapaan';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/SELAMAT_SORE.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/SELAMAT_SORE.webm' where nama = 'SELAMAT SORE' and kategori = 'Sapaan';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/SELAMAT_MALAM.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/SELAMAT_MALAM.webm' where nama = 'SELAMAT MALAM' and kategori = 'Sapaan';
update public.isyarat set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/MAAF.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/MAAF.webm' where nama = 'MAAF' and kategori = 'Sapaan';

-- SELESAI.
-- Cek di Table Editor proyek isyarat_app (5 tabel, REDESAIN 10 Des 2026
-- + TANPA BOOKMARK 12 Des 2026 + PROGRES PER ISYARAT dan HAPUS 3 TABEL
-- 17 Des 2026):
--   profil, modul, isyarat, soal_kuis, progres_isyarat_pengguna.
-- Isi akhir: 3 modul (Abjad A-Z, Angka 0-9, Sapaan), 43 isyarat
-- (Abjad A-Z 26, Angka 0-9 10, Sapaan 7), 25 soal kuis
-- (5 Abjad, 5 Angka, 15 Sapaan). Tanpa lencana dan tanpa notifikasi.
-- File ini SUDAH dijalankan Azis berkali-kali. Kalau dijalankan ulang,
-- baca dulu PERINGATAN di atas: tabel/kolom gamifikasi lama, tabel
-- bookmarks, dan 3 tabel (user_progress, translation_history,
-- quiz_results) ikut terhapus. Atau jalankan HANYA
-- bagian UPDATE LINK STORAGE di atas, supaya link lama diganti jadi link Storage.
-- Kalau ada error saat Run, baca pesan errornya: biasanya karena tabel
-- lama di isyarat_app punya kolom yang beda nama. Jangan hapus tabel
-- yang sudah ada untuk memperbaikinya — kabari dulu, lalu perbaiki
-- dengan ALTER TABLE ... ADD COLUMN IF NOT EXISTS seperti di file ini.
-- ==============================================================================

-- ==============================================================================
-- PERBAIKAN RLS (5 Desember 2026) — JALANKAN ULANG BAGIAN INI DI SQL EDITOR
-- Masalah: policy di atas dibuat dengan pengecekan "kalau belum ada"
-- (IF NOT EXISTS). Kalau di isyarat_app sudah ada policy dengan NAMA YANG
-- SAMA tapi isi yang salah (misalnya dari skema lama teman Azis), policy
-- yang benar tidak pernah dibuat — dan penulisan ke database diam-diam
-- ditolak (update mengembalikan sukses tapi 0 baris berubah). Itu salah
-- satu penyebab XP kuis tidak tersimpan di ronde lalu.
-- Perbaikan: HAPUS dulu policy lama untuk tabel yang ditulis aplikasi
-- (profil, progres_isyarat_pengguna), lalu BUAT ULANG tanpa
-- pengecekan. Aman dijalankan ulang: DROP ... IF EXISTS tidak error
-- kalau policy-nya memang belum ada.
-- REDESAIN (10 Des 2026): policy user_badges dihapus (tabelnya dihapus).
-- Catatan: tabel modul/isyarat/soal_kuis hanya dibaca aplikasi,
-- isinya diubah lewat SQL Editor.
-- ==============================================================================
drop policy if exists "Pengguna dapat membaca profil sendiri" on public.profil;
drop policy if exists "Pengguna dapat memperbarui profil sendiri" on public.profil;
drop policy if exists "Pengguna dapat menambah profil sendiri" on public.profil;
create policy "Pengguna dapat membaca profil sendiri"
  on public.profil for select using (auth.uid() = id_pengguna);
create policy "Pengguna dapat memperbarui profil sendiri"
  on public.profil for update using (auth.uid() = id_pengguna);
create policy "Pengguna dapat menambah profil sendiri"
  on public.profil for insert with check (auth.uid() = id_pengguna);

-- Progres per isyarat (17 Desember 2026): sama seperti di atas, hapus
-- dulu policy lama dengan nama yang sama lalu buat ulang yang benar.
drop policy if exists "Pengguna dapat membaca progres isyarat sendiri" on public.progres_isyarat_pengguna;
drop policy if exists "Pengguna dapat menyimpan progres isyarat sendiri" on public.progres_isyarat_pengguna;
drop policy if exists "Pengguna dapat menghapus progres isyarat sendiri" on public.progres_isyarat_pengguna;
create policy "Pengguna dapat membaca progres isyarat sendiri"
  on public.progres_isyarat_pengguna for select using (auth.uid() = id_pengguna);
create policy "Pengguna dapat menyimpan progres isyarat sendiri"
  on public.progres_isyarat_pengguna for insert with check (auth.uid() = id_pengguna);
create policy "Pengguna dapat menghapus progres isyarat sendiri"
  on public.progres_isyarat_pengguna for delete using (auth.uid() = id_pengguna);

-- ==============================================================================
-- KEBIJAKAN STORAGE — bucket "avatars" (foto profil)
-- REDESAIN (10 Des 2026). PRASYARAT: bucket publik bernama 'avatars'
-- HARUS dibuat dulu secara manual di dashboard Supabase
-- (Storage -> New bucket -> public, nama: avatars) — SQL tidak bisa
-- membuat bucket. Kebijakan di bawah ini mengatur siapa yang boleh
-- apa di bucket itu, setelah bucket dibuat:
--   * semua pengguna yang login boleh MELIHAT foto profil (bucket publik),
--   * tiap pengguna hanya boleh mengunggah / mengubah / menghapus foto
--     di foldernya sendiri (folder = id pengguna, sesuai path yang
--     dipakai aplikasi: <id pengguna>/avatar_<waktu>.<ekstensi>).
-- Aman dijalankan ulang: tiap policy dibuat hanya kalau belum ada.
-- ==============================================================================
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Foto profil dapat dibaca semua pengguna login') then
    create policy "Foto profil dapat dibaca semua pengguna login"
      on storage.objects for select
      using (bucket_id = 'avatars');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Pengguna dapat mengunggah foto profil sendiri') then
    create policy "Pengguna dapat mengunggah foto profil sendiri"
      on storage.objects for insert
      with check (bucket_id = 'avatars' and auth.uid()::text = (storage.foldername(name))[1]);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Pengguna dapat memperbarui foto profil sendiri') then
    create policy "Pengguna dapat memperbarui foto profil sendiri"
      on storage.objects for update
      using (bucket_id = 'avatars' and auth.uid()::text = (storage.foldername(name))[1]);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Pengguna dapat menghapus foto profil sendiri') then
    create policy "Pengguna dapat menghapus foto profil sendiri"
      on storage.objects for delete
      using (bucket_id = 'avatars' and auth.uid()::text = (storage.foldername(name))[1]);
  end if;
end $$;
-- Riwayat Kuis KONEKSIBI (21 Desember 2026, persetujuan Azis)
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang.
create table if not exists public.riwayat_kuis (
  id_riwayat uuid default gen_random_uuid() primary key,
  id_pengguna uuid references public.profil(id_pengguna) on delete cascade not null,
  jenis_kuis text not null check (jenis_kuis in ('Abjad', 'Angka', 'Sapaan', 'Harian')),
  skor_benar integer not null check (skor_benar >= 0),
  total_soal integer not null check (total_soal > 0),
  dibuat_pada timestamp with time zone default timezone('utc'::text, now()) not null,
  check (skor_benar <= total_soal)
);

create index if not exists idx_riwayat_kuis_pengguna_waktu
  on public.riwayat_kuis (id_pengguna, dibuat_pada desc);

alter table public.riwayat_kuis enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'riwayat_kuis' and policyname = 'Pengguna dapat membaca riwayat kuis sendiri') then
    create policy "Pengguna dapat membaca riwayat kuis sendiri"
      on public.riwayat_kuis for select using (auth.uid() = id_pengguna);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'riwayat_kuis' and policyname = 'Pengguna dapat menyimpan riwayat kuis sendiri') then
    create policy "Pengguna dapat menyimpan riwayat kuis sendiri"
      on public.riwayat_kuis for insert with check (auth.uid() = id_pengguna);
  end if;
end $$;
