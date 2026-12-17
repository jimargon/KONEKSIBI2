-- ==============================================================================
-- SKEMA DATABASE DEMO: KONEKSIBI (Kamus Isyarat BISINDO)
-- Proyek Supabase: isyarat_app
-- File ini BARU, dan TIDAK mengubah file supabase_schema.sql yang lama.
-- Versi REDESAIN (10 Desember 2026) + TANPA BOOKMARK (12 Desember 2026)
-- + PROGRES PER ISYARAT (17 Desember 2026):
-- 8 tabel, 45 isyarat, 45+ pelajaran (3 modul), 15 soal kuis. Tanpa
-- XP/level/streak/lencana/notifikasi/pengaturan/TTS/bookmark. Semua data aplikasi ada di database, bukan lagi ditulis
-- di dalam kode aplikasi.
-- ==============================================================================
--
-- CARA PAKAI (baca dulu, pelan-pelan):
-- 1. Buka dashboard Supabase proyek isyarat_app.
-- 2. Di kiri, klik "SQL Editor", lalu "New query".
-- 3. Tempel SELURUH isi file ini ke kotak query itu.
-- 4. Klik "Run". Tunggu sampai muncul "Success. No rows returned".
-- 5. Buka "Table Editor" dan cek 8 tabel: profiles, lessons, signs,
--    quiz_results, quiz_questions, translation_history, user_progress,
--    user_sign_progress.
--
-- FILE INI SUDAH DIJALANKAN Azis berkali-kali (terakhir 17 Desember 2026).
-- Versi PROGRES PER ISYARAT (17 Desember 2026) WAJIB dijalankan ulang
-- supaya tabel baru user_sign_progress dibuat dan progres modul lama
-- yang sudah selesai dipindahkan jadi progres per isyarat (backfill,
-- lihat bagian tabel 8 di bawah). Versi TANPA BOOKMARK juga wajib
-- dijalankan ulang supaya tabel bookmarks ikut terhapus (lihat
-- PERINGATAN di bawah). Atau jalankan HANYA bagian
-- UPDATE LINK STORAGE di akhir file, supaya link lama diganti jadi link
-- Supabase Storage. Tabel quiz_results, translation_history, dan
-- user_progress masih kosong sampai ada pengguna yang daftar,
-- mengerjakan kuis, atau menerjemahkan — itu normal.

-- PERINGATAN REDESAIN (10 Desember 2026) — BACA DULU SEBELUM KLIK RUN:
-- Menjalankan ulang file ini MENGHAPUS data lama berikut (itu memang
-- tujuan perombakan ini, bukan kesalahan):
--   * tabel notifications, badges, user_badges, user_settings (beserta
--     semua isinya: template notifikasi, lencana, pengaturan),
--   * kolom level, xp, streak, progres di tabel profiles (jadi XP,
--     level, streak, dan rekor lama hilang),
--   * fungsi tambah_xp, hitung_level_dari_xp, dan trigger
--     perbarui_level_profiles,
--   * tabel bookmarks beserta semua isinya (fitur bookmark dihapus
--     12 Desember 2026 atas keputusan Azis).
-- Data lain (akun, modul, isyarat, hasil kuis, riwayat terjemahan,
-- progres modul) TIDAK dihapus. Seed di bawah memakai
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
drop trigger if exists perbarui_level_profiles on public.profiles;
drop function if exists public.perbarui_level_profiles();
drop function if exists public.hitung_level_dari_xp(integer);
alter table public.profiles drop column if exists level;
alter table public.profiles drop column if exists xp;
alter table public.profiles drop column if exists streak;
alter table public.profiles drop column if exists progres;

-- ==============================================================================
-- 1. TABEL profiles — data tiap pengguna
--    REDESAIN (10 Des 2026): kolom gamifikasi (level, xp, streak, progres)
--    DIHAPUS (lihat blok REDESAIN di atas). Kolom baru: avatar_url, phone,
--    gender — untuk halaman Profil yang bisa diedit. Nama dan email tetap
--    ada seperti sebelumnya. Email hanya ditampilkan, tidak bisa diubah.
--    Tanpa kolom bio (Azis: "bio gausah").
-- ==============================================================================
create table if not exists public.profiles (
  id uuid references auth.users on delete cascade primary key,
  nama text not null,
  email text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists phone text;
alter table public.profiles add column if not exists gender text;
-- avatar_url: URL foto profil di Supabase Storage bucket "avatars" (publik).
--    Foto diunggah aplikasi ke <id pengguna>/avatar_<waktu>.<ekstensi>.
-- phone: nomor HP pengguna, bisa diisi/diubah di halaman Profil.
-- gender: jenis kelamin, 'Laki-laki' atau 'Perempuan', dipilih di halaman Profil.

-- Trigger: profile otomatis dibuat saat registrasi baru via Supabase Auth.
-- (Sama seperti di supabase_schema.sql yang lama.)
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, nama, email)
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
  for each row execute procedure public.handle_new_user();

-- ==============================================================================
-- 2. TABEL lessons — modul belajar
--    Satu baris = satu modul (misal: Abjad BISINDO Dasar).
--    Kategori di database lama: 'Abjad', 'Angka', 'Percakapan'.
--    Modul "Sapaan & Ungkapan Sehari-hari" memakai kategori 'Percakapan'
--    supaya aplikasi lama tetap jalan. Di dokumen demo, kategori ini
--    disebut "Sapaan".
-- ==============================================================================
create table if not exists public.lessons (
  id uuid default gen_random_uuid() primary key,
  kategori text not null,
  judul text not null,
  urutan integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.lessons add column if not exists deskripsi text;
alter table public.lessons add column if not exists gambar_url text;
alter table public.lessons add column if not exists video_url text;

-- ==============================================================================
-- 3. TABEL signs — tiap isyarat di Kamus dan di pelajaran
--    Satu baris = satu isyarat (misal: 'A', '1', 'HALO').
--    Kolom contoh_kalimat dan video_url ditambahkan ke tabel lama.
--    GAMBAR (gambar_url): untuk Abjad A-Z memakai 1 foto per huruf dari
--    dataset publik rhiosutoyo/Indonesian-Sign-Language-BISINDO-Hand-Sign-
--    Detection-Dataset di GitHub (lisensi MIT, 520 foto A-Z, DOI
--    10.1109/ICRAIE59459.2023.10468194). Foto-foto itu SUDAH DIUNGGAH
--    ke Supabase Storage bucket "signs" (publik) di proyek isyarat_app,
--    jadi gambar_url di bawah ini memakai URL Storage, bukan lagi URL
--    mentah GitHub. Contoh: .../signs/images/A.jpg
--    Untuk Angka 0-9 dan 8 sapaan (HALO, MAAF, TOLONG, SAMA-SAMA,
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
create table if not exists public.signs (
  id uuid default gen_random_uuid() primary key,
  lesson_id uuid references public.lessons(id) on delete set null,
  label text not null,
  gambar_url text not null,
  deskripsi_gerakan text not null,
  kategori text default 'Umum',
  langkah_panduan jsonb,
  perhatian_khusus text,
  tipe_tangan text,
  arah_gerak text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.signs add column if not exists langkah_panduan jsonb;
alter table public.signs add column if not exists perhatian_khusus text;
alter table public.signs add column if not exists tipe_tangan text;
alter table public.signs add column if not exists arah_gerak text;
alter table public.signs add column if not exists contoh_kalimat text;
alter table public.signs add column if not exists video_url text;
-- Supaya Angka dan Sapaan (yang belum ada foto publiknya) bisa disimpan
-- dengan gambar_url NULL, bukan dipaksa isi alamat file yang tidak ada.
alter table public.signs alter column gambar_url drop not null;

-- ==============================================================================
-- 4. TABEL quiz_results — hasil kuis tiap pengguna
--    Kolom lesson_id tetap wajib (not null) seperti skema lama: isi dengan
--    id lesson dari modul kuisnya. Kolom baru: quiz_id (nama kuis, misal
--    'kuis-abjad'), jawaban_benar, dan jawaban_salah.
--    REDESAIN (10 Des 2026): hasil kuis hanya skor — skor, total_soal,
--    jawaban_benar, jawaban_salah. Tanpa XP, tanpa level, tanpa lencana.
-- ==============================================================================
create table if not exists public.quiz_results (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  lesson_id uuid references public.lessons(id) on delete cascade not null,
  skor integer not null default 0,
  total_soal integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.quiz_results add column if not exists quiz_id text;
alter table public.quiz_results add column if not exists jawaban_benar integer not null default 0;
alter table public.quiz_results add column if not exists jawaban_salah integer not null default 0;

-- ==============================================================================
-- 5. TABEL quiz_questions — bank soal kuis (BARU)
--    Satu bank soal dipakai untuk kuis modul dan kuis harian, supaya
--    soalnya tidak diulang-ulang di dua tempat.
--    pilihan_jawaban: array JSON, contoh: ["A", "B", "C", "D"]
--    jawaban_benar: satu nilai dari pilihan_jawaban itu.
--    gambar_url: boleh kosong (NULL) sampai gambar isyarat soalnya ada.
-- ==============================================================================
create table if not exists public.quiz_questions (
  id uuid default gen_random_uuid() primary key,
  lesson_id uuid references public.lessons(id) on delete set null,
  modul text not null,
  pertanyaan text not null,
  pilihan_jawaban jsonb not null,
  jawaban_benar text not null,
  penjelasan text,
  gambar_url text,
  urutan integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 6. TABEL translation_history — riwayat Penerjemah tiap pengguna (BARU)
--    Riwayat tersimpan per pengguna, jadi tidak hilang waktu aplikasi
--    ditutup, dan bisa dibuka lagi di HP lain.
-- ==============================================================================
create table if not exists public.translation_history (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  teks_asli text,
  teks_hasil text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 7. TABEL user_progress — progres belajar tiap pengguna (BARU)
--     Satu baris = satu pengguna + satu modul. persen 0-100.
-- ==============================================================================
create table if not exists public.user_progress (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  lesson_id uuid references public.lessons(id) on delete cascade not null,
  persen integer not null default 0,
  selesai boolean not null default false,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 8. TABEL user_sign_progress — progres per isyarat (17 Desember 2026)
--     Satu baris = satu pengguna + satu isyarat yang sudah ditandai
--     selesai di halaman pelajaran. Persen modul dihitung aplikasi
--     dari tabel ini: isyarat selesai / total isyarat modul x 100
--     (dibulatkan). Contoh: huruf A selesai dari 26 huruf = 4%.
--     Sebelumnya tombol "Tandai Selesai" di halaman satu huruf
--     langsung membuat seluruh modul 100% — itu yang diperbaiki.
--     user_progress.persen/selesai tetap ada sebagai ringkasan turunan
--     yang disinkronkan aplikasi tiap kali isyarat ditandai/dibatalkan.
-- ==============================================================================
create table if not exists public.user_sign_progress (
  user_id uuid references auth.users(id) on delete cascade not null,
  sign_id uuid references public.signs(id) on delete cascade not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  primary key (user_id, sign_id)
);

-- BACKFILL (17 Desember 2026): modul lama yang sudah selesai
-- (user_progress.selesai = true) dipindahkan jadi semua isyarat modul
-- itu selesai, supaya progres lama tidak hilang. Aman dijalankan
-- ulang: ON CONFLICT DO NOTHING, baris yang sudah ada tidak digandakan
-- dan tanda selesai per isyarat yang sudah dibatalkan pengguna tidak
-- dihidupkan lagi selama modulnya tidak lagi berstatus selesai.
insert into public.user_sign_progress (user_id, sign_id)
select up.user_id, s.id
from public.user_progress up
join public.signs s on s.lesson_id = up.lesson_id
where up.selesai = true
on conflict (user_id, sign_id) do nothing;

-- ==============================================================================
-- INDEKS ANTI-DUPLIKAT (aman dijalankan ulang)
-- ==============================================================================
create unique index if not exists ux_lessons_kategori_judul
  on public.lessons (kategori, judul);
create unique index if not exists ux_signs_lesson_label
  on public.signs (lesson_id, label);
create unique index if not exists ux_quiz_questions_modul_pertanyaan
  on public.quiz_questions (modul, pertanyaan);
create unique index if not exists ux_user_progress_user_lesson
  on public.user_progress (user_id, lesson_id);

-- ==============================================================================
-- KEAMANAN: Row Level Security (RLS)
-- Aturan sederhana:
-- - profiles, quiz_results, translation_history: pengguna cuma
--   bisa baca/tulis datanya sendiri.
-- - lessons, signs, quiz_questions: semua pengguna yang sudah login bisa
--   membaca. Hanya pemilik database (lewat SQL Editor / service role)
--   yang bisa menambah atau mengubah isinya — aplikasi tidak menulis
--   langsung ke tabel ini.
-- Policy dibuat dengan pengecekan dulu, supaya file ini aman dijalankan
-- ulang tanpa error "policy already exists".
-- ==============================================================================
alter table public.profiles enable row level security;
alter table public.lessons enable row level security;
alter table public.signs enable row level security;
alter table public.quiz_results enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.translation_history enable row level security;
alter table public.user_progress enable row level security;
alter table public.user_sign_progress enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profiles' and policyname = 'Pengguna dapat membaca profil sendiri') then
    create policy "Pengguna dapat membaca profil sendiri"
      on public.profiles for select using (auth.uid() = id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profiles' and policyname = 'Pengguna dapat memperbarui profil sendiri') then
    create policy "Pengguna dapat memperbarui profil sendiri"
      on public.profiles for update using (auth.uid() = id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'profiles' and policyname = 'Pengguna dapat menambah profil sendiri') then
    create policy "Pengguna dapat menambah profil sendiri"
      on public.profiles for insert with check (auth.uid() = id);
  end if;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'lessons' and policyname = 'Materi dapat dibaca semua pengguna login') then
    create policy "Materi dapat dibaca semua pengguna login"
      on public.lessons for select using (auth.role() = 'authenticated');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'signs' and policyname = 'Kamus dan isyarat dapat dibaca semua pengguna login') then
    create policy "Kamus dan isyarat dapat dibaca semua pengguna login"
      on public.signs for select using (auth.role() = 'authenticated');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'quiz_questions' and policyname = 'Soal kuis dapat dibaca semua pengguna login') then
    create policy "Soal kuis dapat dibaca semua pengguna login"
      on public.quiz_questions for select using (auth.role() = 'authenticated');
  end if;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'quiz_results' and policyname = 'Pengguna dapat membaca hasil kuis sendiri') then
    create policy "Pengguna dapat membaca hasil kuis sendiri"
      on public.quiz_results for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'quiz_results' and policyname = 'Pengguna dapat menyimpan hasil kuis sendiri') then
    create policy "Pengguna dapat menyimpan hasil kuis sendiri"
      on public.quiz_results for insert with check (auth.uid() = user_id);
  end if;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'translation_history' and policyname = 'Pengguna dapat membaca riwayat terjemahan sendiri') then
    create policy "Pengguna dapat membaca riwayat terjemahan sendiri"
      on public.translation_history for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'translation_history' and policyname = 'Pengguna dapat menyimpan riwayat terjemahan sendiri') then
    create policy "Pengguna dapat menyimpan riwayat terjemahan sendiri"
      on public.translation_history for insert with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'translation_history' and policyname = 'Pengguna dapat menghapus riwayat terjemahan sendiri') then
    create policy "Pengguna dapat menghapus riwayat terjemahan sendiri"
      on public.translation_history for delete using (auth.uid() = user_id);
  end if;
end $$;

-- RLS untuk tabel user_progress (blok kedua, supaya aman dijalankan ulang).
-- REDESAIN (10 Des 2026): policy lencana/notifikasi/pengaturan dihapus
-- bersama tabelnya (lihat blok REDESAIN di atas).
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_progress' and policyname = 'Pengguna dapat membaca progres sendiri') then
    create policy "Pengguna dapat membaca progres sendiri"
      on public.user_progress for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_progress' and policyname = 'Pengguna dapat menyimpan progres sendiri') then
    create policy "Pengguna dapat menyimpan progres sendiri"
      on public.user_progress for insert with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_progress' and policyname = 'Pengguna dapat memperbarui progres sendiri') then
    create policy "Pengguna dapat memperbarui progres sendiri"
      on public.user_progress for update using (auth.uid() = user_id);
  end if;

  -- Progres per isyarat (17 Desember 2026): hanya pemiliknya yang
  -- boleh membaca, menambah (tandai selesai), dan menghapus
  -- (batalkan tanda selesai) barisnya sendiri.
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_sign_progress' and policyname = 'Pengguna dapat membaca progres isyarat sendiri') then
    create policy "Pengguna dapat membaca progres isyarat sendiri"
      on public.user_sign_progress for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_sign_progress' and policyname = 'Pengguna dapat menyimpan progres isyarat sendiri') then
    create policy "Pengguna dapat menyimpan progres isyarat sendiri"
      on public.user_sign_progress for insert with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_sign_progress' and policyname = 'Pengguna dapat menghapus progres isyarat sendiri') then
    create policy "Pengguna dapat menghapus progres isyarat sendiri"
      on public.user_sign_progress for delete using (auth.uid() = user_id);
  end if;

end $$;

-- ==============================================================================
-- SEED DATA AWAL — MODUL (lessons)
-- 3 modul untuk demo, id tetap sama seperti di supabase_schema.sql yang lama
-- supaya data signs yang sudah ada tetap terhubung. Ditambah 1 baris
-- "Kuis Harian" (bukan modul) sebagai target foreign key hasil kuis harian.
-- ==============================================================================
insert into public.lessons (id, kategori, judul, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Abjad BISINDO Dasar (A - Z)', 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka Dasar (0 - 9)', 2),
  ('33333333-3333-3333-3333-333333333333', 'Percakapan', 'Sapaan & Ungkapan Sehari-hari', 3),
  ('44444444-4444-4444-4444-444444444444', 'Kuis Harian', 'Kuis Harian', 4)
on conflict (id) do nothing;

-- Baris "Kuis Harian" di atas BUKAN modul: tidak ada isyarat dan aplikasi
-- menyaringnya dari daftar Belajar (LessonRepository). Baris ini hanya
-- target foreign key quiz_results.lesson_id untuk hasil kuis harian —
-- sebelumnya aplikasi memakai UUID kosong 00000000-... yang tidak ada di
-- tabel ini, jadi INSERT hasil kuis harian selalu gagal dan tidak ada
-- baris kuis harian yang pernah tersimpan. WAJIB menjalankan ulang file
-- ini supaya barisnya ada; tanpa itu kuis harian tetap tidak tersimpan.

-- Perluas judul modul lama ke cakupan penuh (A-Z dan 0-9). Aman dijalankan
-- ulang; kalau judulnya sudah baru, update ini tidak mengubah apa-apa.
update public.lessons set judul = 'Abjad BISINDO Dasar (A - Z)' where id = '11111111-1111-1111-1111-111111111111';
update public.lessons set judul = 'Angka Dasar (0 - 9)' where id = '22222222-2222-2222-2222-222222222222';

-- ==============================================================================
-- SEED DATA AWAL — ISYARAT (signs)
-- 19 isyarat: Abjad A-E (5), Angka 1-5 (5), Sapaan (9).
-- A, B, C, 1, HALO, dan TERIMA KASIH memakai deskripsi dan langkah yang
-- sama persis seperti seed di supabase_schema.sql yang lama (sudah sesuai
-- docs/BISINDO_REFERENCE.md, tetap perlu validasi guru Tuli).
-- D, E, 2, 3, 4, 5, MAAF, TOLONG, SAMA-SAMA, SELAMAT PAGI/SIANG/SORE/MALAM:
-- deskripsinya ditulis "Perlu validasi oleh guru Tuli / GERKATIN", atau
-- memakai deskripsi singkat dari referensi dengan catatan belum
-- terverifikasi. Jangan pakai deskripsi ini sebagai patokan akhir.
-- contoh_kalimat hanya diisi kalau ada di referensi; kalau tidak ada,
-- kolomnya dikosongkan (NULL), bukan dikarang.
-- ==============================================================================
insert into public.signs (lesson_id, label, gambar_url, deskripsi_gerakan, kategori, langkah_panduan, perhatian_khusus, tipe_tangan, arah_gerak, contoh_kalimat) values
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
  ('33333333-3333-3333-3333-333333333333', 'TOLONG', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SAMA-SAMA', NULL, 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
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
on conflict (lesson_id, label) do update set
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
-- SEED DATA AWAL — SOAL KUIS (quiz_questions)
-- 5 soal untuk modul Abjad. Soal memakai deskripsi gerakan yang sudah ada
-- di seed signs di atas, jadi jawabannya bisa dicek dari tabel signs.
-- gambar_url dikosongkan (NULL) sampai gambar isyarat soalnya ada —
-- jangan pakai gambar hasil generate AI.
-- ==============================================================================
insert into public.quiz_questions (lesson_id, modul, pertanyaan, pilihan_jawaban, jawaban_benar, penjelasan, gambar_url, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan mengepalkan kedua tangan dan menyatukan kedua ujung jempol ke atas membentuk segitiga?', '["A", "B", "C", "D"]', 'A', 'Huruf A memakai dua tangan, kedua ujung jempol bertemu ke atas membentuk segitiga. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan membuka empat jari tangan kanan ke atas dan menekuk jempol menyentuh telapak tangan?', '["A", "B", "C", "D"]', 'B', 'Huruf B: empat jari tegak ke atas, jempol ditekuk menyentuh telapak tangan. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Huruf BISINDO apa yang dibentuk dengan melengkungkan telapak tangan kanan menyerupai huruf C ke arah depan?', '["A", "B", "C", "D"]', 'C', 'Huruf C: telapak tangan melengkung seperti huruf C. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Isyarat apa yang dibentuk dengan membuka telapak tangan di dekat pelipis lalu melambaikan perlahan ke kanan?', '["HALO", "TERIMA KASIH", "MAAF", "TOLONG"]', 'HALO', 'HALO: tangan terbuka di dekat pelipis, lambaikan perlahan ke kanan dengan senyuman. Perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Isyarat apa yang dibentuk dengan menyentuhkan ujung jari tangan kanan ke dagu lalu menggerakkan tangan mendatar ke depan?', '["HALO", "TERIMA KASIH", "MAAF", "TOLONG"]', 'TERIMA KASIH', 'TERIMA KASIH: ujung jari menyentuh dagu, lalu tangan bergerak mendatar ke depan dengan ramah. Perlu validasi oleh guru Tuli / GERKATIN.', null, 5)
on conflict (modul, pertanyaan) do nothing;


-- ==============================================================================
-- SEED TAMBAHAN — ISYARAT BARU (26 isyarat, total jadi 45)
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
insert into public.signs (lesson_id, label, gambar_url, deskripsi_gerakan, kategori, langkah_panduan, perhatian_khusus, tipe_tangan, arah_gerak, contoh_kalimat) values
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
on conflict (lesson_id, label) do nothing;

-- ==============================================================================
-- SEED TAMBAHAN — SOAL KUIS (10 soal, total jadi 15)
-- 5 soal Angka + 5 soal Sapaan. Soal Sapaan hanya memakai HALO dan
-- TERIMA KASIH, karena dua isyarat itu yang deskripsinya ada di referensi.
-- MAAF, TOLONG, SAMA-SAMA, dan SELAMAT PAGI/SIANG/SORE/MALAM tidak
-- dijadikan soal — deskripsinya belum terverifikasi, jadi soalnya
-- akan mengarang gerakan yang belum pasti benar.
-- ==============================================================================
insert into public.quiz_questions (lesson_id, modul, pertanyaan, pilihan_jawaban, jawaban_benar, penjelasan, gambar_url, urutan) values
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan menegakkan jari telunjuk ke atas dan jari lainnya mengepal?', '["1", "2", "3", "5"]', '1', 'Angka 1: telunjuk tegak ke atas, jari lain mengepal. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan dua jari?', '["1", "2", "3", "5"]', '2', 'Angka 2: dua jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan telapak terbuka?', '["1", "3", "4", "5"]', '5', 'Angka 5: telapak terbuka, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan jempol ditambah lima jari?', '["5", "6", "7", "9"]', '6', 'Angka 6: jempol + lima jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka BISINDO apa yang dibentuk dengan empat jari ditambah lima jari?', '["6", "7", "8", "9"]', '9', 'Angka 9: empat jari + lima jari, menurut referensi @ber.isyarat. Perlu validasi oleh guru Tuli / GERKATIN.', null, 5),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dibentuk dengan membuka telapak tangan di dekat pelipis lalu melambaikan perlahan ke kanan?', '["HALO", "TERIMA KASIH", "MAAF", "TOLONG"]', 'HALO', 'HALO: tangan terbuka di dekat pelipis, lambaikan perlahan ke kanan dengan senyuman. Perlu validasi oleh guru Tuli / GERKATIN.', null, 1),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dibentuk dengan menyentuhkan ujung jari tangan kanan ke dagu lalu menggerakkan tangan mendatar ke depan?', '["HALO", "TERIMA KASIH", "MAAF", "TOLONG"]', 'TERIMA KASIH', 'TERIMA KASIH: ujung jari menyentuh dagu, lalu tangan bergerak mendatar ke depan dengan ramah. Perlu validasi oleh guru Tuli / GERKATIN.', null, 2),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dipakai untuk menyapa orang yang baru bertemu?', '["HALO", "TERIMA KASIH", "MAAF", "SAMA-SAMA"]', 'HALO', 'HALO adalah isyarat untuk menyapa. Perlu validasi oleh guru Tuli / GERKATIN.', null, 3),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Isyarat apa yang dipakai untuk mengucapkan terima kasih setelah dibantu?', '["HALO", "TERIMA KASIH", "MAAF", "TOLONG"]', 'TERIMA KASIH', 'TERIMA KASIH adalah isyarat untuk mengucapkan terima kasih. Contoh kalimat di database: "SAYA TERIMA KASIH KAMU BANTU". Perlu validasi oleh guru Tuli / GERKATIN.', null, 4),
  ('33333333-3333-3333-3333-333333333333', 'Sapaan', 'Di mana posisi awal tangan untuk isyarat HALO?', '["Di dekat pelipis", "Di dekat dagu", "Di depan dada", "Di atas kepala"]', 'Di dekat pelipis', 'HALO: tangan terbuka di dekat pelipis, lalu dilambaikan perlahan ke kanan. Perlu validasi oleh guru Tuli / GERKATIN.', null, 5)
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
--    Angka 0-9, HALO, MAAF, TOLONG, SAMA-SAMA, SELAMAT PAGI,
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
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/A.webm' where label = 'A';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/B.webm' where label = 'B';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/C.webm' where label = 'C';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/D.webm' where label = 'D';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/E.webm' where label = 'E';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/F.webm' where label = 'F';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/G.webm' where label = 'G';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/H.webm' where label = 'H';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/I.webm' where label = 'I';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/J.webm' where label = 'J';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/K.webm' where label = 'K';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/L.webm' where label = 'L';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/M.webm' where label = 'M';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/N.webm' where label = 'N';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/O.webm' where label = 'O';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/P.webm' where label = 'P';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Q.webm' where label = 'Q';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/R.webm' where label = 'R';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/S.webm' where label = 'S';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/T.webm' where label = 'T';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/U.webm' where label = 'U';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/V.webm' where label = 'V';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/W.webm' where label = 'W';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/X.webm' where label = 'X';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Y.webm' where label = 'Y';
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Z.webm' where label = 'Z';
-- PERBAIKAN RONDE 4 (item 4): sebelumnya tertulis 'TERIMA KASIH.webm'
-- (pakai spasi), padahal nama file asli di bucket Storage signs/videos/
-- adalah 'TERIMA_KASIH.webm' (garis bawah) — dibuktikan dari file yang
-- diunggah. URL pakai spasi tidak pernah bisa dimuat pemutar video,
-- jadi video TERIMA KASIH di detail Kamus diam di gambar diam.
-- Sekarang diselaraskan dengan nama objek asli (dan dengan bagian
-- UPDATE LINK STORAGE di bawah, yang sudah pakai garis bawah), supaya
-- menjalankan ulang file ini tidak membalikkannya lagi.
update public.signs set video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/TERIMA_KASIH.webm' where label = 'TERIMA KASIH';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/TERIMA_KASIH.jpg' where label = 'TERIMA KASIH';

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
-- Nama kolom yang dipakai di sini adalah "label" — itu nama kolom isyarat
-- di tabel signs di file ini, bukan tebakan.
-- ==============================================================================
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/A.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/A.webm' where label = 'A';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/B.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/B.webm' where label = 'B';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/C.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/C.webm' where label = 'C';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/D.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/D.webm' where label = 'D';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/E.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/E.webm' where label = 'E';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/F.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/F.webm' where label = 'F';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/G.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/G.webm' where label = 'G';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/H.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/H.webm' where label = 'H';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/I.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/I.webm' where label = 'I';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/J.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/J.webm' where label = 'J';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/K.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/K.webm' where label = 'K';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/L.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/L.webm' where label = 'L';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/M.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/M.webm' where label = 'M';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/N.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/N.webm' where label = 'N';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/O.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/O.webm' where label = 'O';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/P.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/P.webm' where label = 'P';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Q.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Q.webm' where label = 'Q';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/R.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/R.webm' where label = 'R';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/S.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/S.webm' where label = 'S';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/T.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/T.webm' where label = 'T';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/U.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/U.webm' where label = 'U';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/V.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/V.webm' where label = 'V';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/W.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/W.webm' where label = 'W';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/X.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/X.webm' where label = 'X';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Y.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Y.webm' where label = 'Y';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/Z.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/Z.webm' where label = 'Z';
update public.signs set gambar_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/images/TERIMA_KASIH.jpg', video_url = 'https://yebffqllepqfsowujbow.supabase.co/storage/v1/object/public/signs/videos/TERIMA_KASIH.webm' where label = 'TERIMA KASIH';
-- ==============================================================================
-- SELESAI.
-- Cek di Table Editor proyek isyarat_app (8 tabel, REDESAIN 10 Des 2026
-- + TANPA BOOKMARK 12 Des 2026 + PROGRES PER ISYARAT 17 Des 2026):
--   profiles, lessons, signs, quiz_results, quiz_questions,
--   translation_history, user_progress, user_sign_progress.
-- Isi akhir: 3 modul (Abjad A-Z, Angka 0-9, Sapaan), 45 isyarat
-- (Abjad A-Z 26, Angka 0-9 10, Sapaan 9), 15 soal kuis
-- (5 Abjad, 5 Angka, 5 Sapaan). Tanpa lencana dan tanpa notifikasi.
-- Tabel quiz_results, translation_history, dan user_progress masih
-- kosong sampai ada pengguna yang daftar, mengerjakan kuis, atau
-- menerjemahkan — itu normal.
-- File ini SUDAH dijalankan Azis berkali-kali (terakhir 10 Desember 2026,
-- versi REDESAIN). Kalau dijalankan ulang, baca dulu PERINGATAN di atas:
-- tabel/kolom gamifikasi lama dan tabel bookmarks ikut terhapus. Atau jalankan HANYA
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
-- Perbaikan: HAPUS dulu policy lama untuk 3 tabel yang ditulis aplikasi
-- (profiles, quiz_results, user_progress), lalu BUAT ULANG tanpa
-- pengecekan. Aman dijalankan ulang: DROP ... IF EXISTS tidak error
-- kalau policy-nya memang belum ada.
-- REDESAIN (10 Des 2026): policy user_badges dihapus (tabelnya dihapus).
-- Catatan: tabel lessons/signs/quiz_questions hanya dibaca aplikasi,
-- isinya diubah lewat SQL Editor.
-- ==============================================================================
drop policy if exists "Pengguna dapat membaca profil sendiri" on public.profiles;
drop policy if exists "Pengguna dapat memperbarui profil sendiri" on public.profiles;
drop policy if exists "Pengguna dapat menambah profil sendiri" on public.profiles;
create policy "Pengguna dapat membaca profil sendiri"
  on public.profiles for select using (auth.uid() = id);
create policy "Pengguna dapat memperbarui profil sendiri"
  on public.profiles for update using (auth.uid() = id);
create policy "Pengguna dapat menambah profil sendiri"
  on public.profiles for insert with check (auth.uid() = id);

drop policy if exists "Pengguna dapat membaca hasil kuis sendiri" on public.quiz_results;
drop policy if exists "Pengguna dapat menyimpan hasil kuis sendiri" on public.quiz_results;
create policy "Pengguna dapat membaca hasil kuis sendiri"
  on public.quiz_results for select using (auth.uid() = user_id);
create policy "Pengguna dapat menyimpan hasil kuis sendiri"
  on public.quiz_results for insert with check (auth.uid() = user_id);

drop policy if exists "Pengguna dapat membaca progres sendiri" on public.user_progress;
drop policy if exists "Pengguna dapat menyimpan progres sendiri" on public.user_progress;
drop policy if exists "Pengguna dapat memperbarui progres sendiri" on public.user_progress;
create policy "Pengguna dapat membaca progres sendiri"
  on public.user_progress for select using (auth.uid() = user_id);
create policy "Pengguna dapat menyimpan progres sendiri"
  on public.user_progress for insert with check (auth.uid() = user_id);
create policy "Pengguna dapat memperbarui progres sendiri"
  on public.user_progress for update using (auth.uid() = user_id);

-- Progres per isyarat (17 Desember 2026): sama seperti di atas, hapus
-- dulu policy lama dengan nama yang sama lalu buat ulang yang benar.
drop policy if exists "Pengguna dapat membaca progres isyarat sendiri" on public.user_sign_progress;
drop policy if exists "Pengguna dapat menyimpan progres isyarat sendiri" on public.user_sign_progress;
drop policy if exists "Pengguna dapat menghapus progres isyarat sendiri" on public.user_sign_progress;
create policy "Pengguna dapat membaca progres isyarat sendiri"
  on public.user_sign_progress for select using (auth.uid() = user_id);
create policy "Pengguna dapat menyimpan progres isyarat sendiri"
  on public.user_sign_progress for insert with check (auth.uid() = user_id);
create policy "Pengguna dapat menghapus progres isyarat sendiri"
  on public.user_sign_progress for delete using (auth.uid() = user_id);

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
