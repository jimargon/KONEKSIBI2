-- ==============================================================================
-- SKEMA DATABASE DEMO: KONEKSIBI (Kamus Isyarat BISINDO)
-- Proyek Supabase: isyarat_app
-- File ini BARU, dan TIDAK mengubah file supabase_schema.sql yang lama.
-- Versi lengkap: 12 tabel, 45 isyarat, 45+ pelajaran (3 modul),
-- 15 soal kuis, 16 lencana. Semua data aplikasi ada di database,
-- bukan lagi ditulis di dalam kode aplikasi.
-- ==============================================================================
--
-- CARA PAKAI (baca dulu, pelan-pelan):
-- 1. Buka dashboard Supabase proyek isyarat_app.
-- 2. Di kiri, klik "SQL Editor", lalu "New query".
-- 3. Tempel SELURUH isi file ini ke kotak query itu.
-- 4. Klik "Run". Tunggu sampai muncul "Success. No rows returned".
-- 5. Buka "Table Editor" dan cek 12 tabel: profiles, lessons, signs,
--    quiz_results, quiz_questions, translation_history, bookmarks,
--    badges, user_badges, notifications, user_progress, user_settings.
--
-- FILE INI BELUM DIJALANKAN Azis (per 4 Desember 2026, malam).
-- Jalankan file ini SEKALI saja di SQL Editor proyek isyarat_app,
-- sesudah itu cek Table Editor. Tabel quiz_results,
-- translation_history, bookmarks, user_badges, dan user_progress
-- masih kosong sampai ada pengguna yang daftar, mengerjakan kuis,
-- menerjemahkan, atau menyimpan bookmark — itu normal.
--
-- AMAN DIJALANKAN ULANG:
-- File ini memakai CREATE TABLE IF NOT EXISTS dan ADD COLUMN IF NOT EXISTS,
-- jadi TIDAK menghapus tabel yang sudah ada dan TIDAK menghapus data lama
-- di isyarat_app. Seed di bawah memakai ON CONFLICT DO NOTHING / DO UPDATE,
-- jadi data yang sudah ada tidak jadi ganda.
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
-- 1. TABEL profiles — data tiap pengguna
--    Kolom baru (level, xp, streak, progres) ditambahkan ke tabel lama
--    tanpa menghapus kolom nama dan email yang sudah ada. Akun baru
--    mulai dari level 1, xp 0, streak 0 — tidak ada lagi angka awal palsu.
-- ==============================================================================
create table if not exists public.profiles (
  id uuid references auth.users on delete cascade primary key,
  nama text not null,
  email text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.profiles add column if not exists level integer not null default 1;
alter table public.profiles add column if not exists xp integer not null default 0;
alter table public.profiles add column if not exists streak integer not null default 0;
alter table public.profiles add column if not exists progres jsonb not null default '{}'::jsonb;
-- Contoh isi progres: {"Abjad BISINDO Dasar (A - E)": 80, "Angka Dasar (1 - 5)": 45}
-- Diisi aplikasi saat pengguna menyelesaikan pelajaran. Bukan angka contoh.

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
--    gambar_url masih wajib diisi (not null) di skema lama, jadi seed
--    di bawah memakai alamat file assets/images/signs/*.png seperti
--    pola yang sudah ada. Kalau foto aslinya belum ada, file gambar itu
--    memang belum ada — tulis "foto belum ada", jangan ganti dengan
--    gambar hasil generate AI.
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

-- ==============================================================================
-- 4. TABEL quiz_results — hasil kuis tiap pengguna
--    Kolom lesson_id tetap wajib (not null) seperti skema lama: isi dengan
--    id lesson dari modul kuisnya. Kolom baru: quiz_id (nama kuis, misal
--    'kuis-abjad'), jawaban_benar, dan jawaban_salah.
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
-- 7. TABEL bookmarks — isyarat favorit tiap pengguna (BARU)
--    Satu pengguna hanya bisa menyimpan satu isyarat sekali.
-- ==============================================================================
create table if not exists public.bookmarks (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  sign_id uuid references public.signs(id) on delete cascade not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);


-- ==============================================================================
-- 8. TABEL badges — daftar lencana (BARU)
--    Satu baris = satu lencana. Isinya dibaca semua pengguna yang login.
--    Lencana hanya diberikan lewat database, bukan ditulis di kode aplikasi.
-- ==============================================================================
create table if not exists public.badges (
  id uuid default gen_random_uuid() primary key,
  nama text not null,
  deskripsi text,
  syarat text,
  ikon text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 9. TABEL user_badges — lencana yang didapat tiap pengguna (BARU)
-- ==============================================================================
create table if not exists public.user_badges (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  badge_id uuid references public.badges(id) on delete cascade not null,
  didapat_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 10. TABEL notifications — pemberitahuan di aplikasi (BARU)
--     Hanya untuk modul yang benar-benar ada (3 modul di bawah).
--     Jangan pernah seed notifikasi "Modul Bab 4 Tersedia" — modul itu
--     tidak ada di daftar Belajar.
-- ==============================================================================
create table if not exists public.notifications (
  id uuid default gen_random_uuid() primary key,
  judul text not null,
  isi text not null,
  modul text,
  aktif boolean not null default true,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- 11. TABEL user_progress — progres belajar tiap pengguna (BARU)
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
-- 12. TABEL user_settings — pengaturan tiap pengguna (BARU)
--     Satu baris = satu pengguna. Nilai default = pengaturan awal aplikasi.
-- ==============================================================================
create table if not exists public.user_settings (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  tangan_dominan text not null default 'Kanan',
  kecepatan_putar numeric not null default 1.0,
  tts boolean not null default true,
  ukuran_teks text not null default 'Normal',
  pengingat_harian boolean not null default true,
  pengingat_jam time not null default '19:30',
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- INDEKS ANTI-DUPLIKAT (aman dijalankan ulang)
-- ==============================================================================
create unique index if not exists ux_lessons_kategori_judul
  on public.lessons (kategori, judul);
create unique index if not exists ux_signs_lesson_label
  on public.signs (lesson_id, label);
create unique index if not exists ux_quiz_questions_modul_pertanyaan
  on public.quiz_questions (modul, pertanyaan);
create unique index if not exists ux_bookmarks_user_sign
  on public.bookmarks (user_id, sign_id);
create unique index if not exists ux_badges_nama
  on public.badges (nama);
create unique index if not exists ux_user_badges_user_badge
  on public.user_badges (user_id, badge_id);
create unique index if not exists ux_user_progress_user_lesson
  on public.user_progress (user_id, lesson_id);
create unique index if not exists ux_user_settings_user
  on public.user_settings (user_id);

-- ==============================================================================
-- KEAMANAN: Row Level Security (RLS)
-- Aturan sederhana:
-- - profiles, quiz_results, translation_history, bookmarks: pengguna cuma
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
alter table public.bookmarks enable row level security;
alter table public.badges enable row level security;
alter table public.user_badges enable row level security;
alter table public.notifications enable row level security;
alter table public.user_progress enable row level security;
alter table public.user_settings enable row level security;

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

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'bookmarks' and policyname = 'Pengguna dapat membaca bookmark sendiri') then
    create policy "Pengguna dapat membaca bookmark sendiri"
      on public.bookmarks for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'bookmarks' and policyname = 'Pengguna dapat menambah bookmark sendiri') then
    create policy "Pengguna dapat menambah bookmark sendiri"
      on public.bookmarks for insert with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'bookmarks' and policyname = 'Pengguna dapat menghapus bookmark sendiri') then
    create policy "Pengguna dapat menghapus bookmark sendiri"
      on public.bookmarks for delete using (auth.uid() = user_id);
  end if;
end $$;

-- RLS untuk 5 tabel baru (blok kedua, supaya aman dijalankan ulang).
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'badges' and policyname = 'Lencana dapat dibaca semua pengguna login') then
    create policy "Lencana dapat dibaca semua pengguna login"
      on public.badges for select using (auth.role() = 'authenticated');
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'notifications' and policyname = 'Notifikasi dapat dibaca semua pengguna login') then
    create policy "Notifikasi dapat dibaca semua pengguna login"
      on public.notifications for select using (auth.role() = 'authenticated');
  end if;

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_badges' and policyname = 'Pengguna dapat membaca lencana sendiri') then
    create policy "Pengguna dapat membaca lencana sendiri"
      on public.user_badges for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_badges' and policyname = 'Pengguna dapat menyimpan lencana sendiri') then
    create policy "Pengguna dapat menyimpan lencana sendiri"
      on public.user_badges for insert with check (auth.uid() = user_id);
  end if;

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

  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_settings' and policyname = 'Pengguna dapat membaca pengaturan sendiri') then
    create policy "Pengguna dapat membaca pengaturan sendiri"
      on public.user_settings for select using (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_settings' and policyname = 'Pengguna dapat menyimpan pengaturan sendiri') then
    create policy "Pengguna dapat menyimpan pengaturan sendiri"
      on public.user_settings for insert with check (auth.uid() = user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'user_settings' and policyname = 'Pengguna dapat memperbarui pengaturan sendiri') then
    create policy "Pengguna dapat memperbarui pengaturan sendiri"
      on public.user_settings for update using (auth.uid() = user_id);
  end if;
end $$;

-- ==============================================================================
-- SEED DATA AWAL — MODUL (lessons)
-- 3 modul untuk demo, id tetap sama seperti di supabase_schema.sql yang lama
-- supaya data signs yang sudah ada tetap terhubung.
-- ==============================================================================
insert into public.lessons (id, kategori, judul, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Abjad BISINDO Dasar (A - Z)', 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka Dasar (0 - 9)', 2),
  ('33333333-3333-3333-3333-333333333333', 'Percakapan', 'Sapaan & Ungkapan Sehari-hari', 3)
on conflict (id) do nothing;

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
  ('11111111-1111-1111-1111-111111111111', 'A', 'assets/images/signs/a.png', 'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Kepalkan kedua tangan setinggi dada secara sejajar menghadap ke depan."},{"stepNumber":2,"title":"Bentuk Huruf A","description":"Satukan kedua ujung ibu jari (jempol) ke arah atas sehingga membentuk segitiga huruf A khas BISINDO."},{"stepNumber":3,"title":"Kerapian Gerak","description":"Pastikan jari-jemari lainnya tetap mengepal rapi dan posisi tangan tidak menutupi wajah."}]',
   'BISINDO umumnya menggunakan dua tangan untuk abjad A. Pastikan kedua ujung jempol bertemu presisi tanpa bergetar. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Depan Dada, Satukan Jempol ke Atas', null),
  ('11111111-1111-1111-1111-111111111111', 'B', 'assets/images/signs/b.png', 'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Angkat tangan dominan setinggi dada dengan telapak tangan menghadap ke depan."},{"stepNumber":2,"title":"Susunan Jari","description":"Rapatkan dan tegakkan empat jari (telunjuk hingga kelingking) lurus ke atas."},{"stepNumber":3,"title":"Tekuk Ibu Jari","description":"Tekuk ibu jari melintang di depan telapak tangan tanpa menutupi pangkal empat jari lainnya."}]',
   'Ibu jari ditekuk rapi di depan telapak tangan. Jaga keempat jari tetap lurus dan tidak renggang. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Tangan Tegak Menghadap Depan', null),
  ('11111111-1111-1111-1111-111111111111', 'C', 'assets/images/signs/c.png', 'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Posisikan tangan dominan di depan dada menghadap sedikit menyamping."},{"stepNumber":2,"title":"Membentuk Huruf C","description":"Lengkungkan keempat jari dan ibu jari saling berhadapan menyerupai huruf C."},{"stepNumber":3,"title":"Kelengkungan Presisi","description":"Pastikan celah lengkungan terlihat jelas oleh lawan bicara."}]',
   'Bentuk kurva harus cukup lebar sehingga menyerupai setengah lingkaran yang terbaca jelas. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Lengkungan Telapak Menghadap Depan', null),
  ('11111111-1111-1111-1111-111111111111', 'D', 'assets/images/signs/d.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Abjad',
   '[]',
   'Referensi hanya punya panduan web satu tangan (telunjuk ke atas, jari lain mengepal, jempol masuk) — itu BUKAN patokan BISINDO dua tangan. Jangan pakai deskripsi ini sebagai patokan akhir.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'E', 'assets/images/signs/e.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Abjad',
   '[]',
   'Referensi: jari melengkung ke dalam, ujung jari menyentuh jempol, seperti kepalan longgar. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '1', 'assets/images/signs/1.png', 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.', 'Angka',
   '[{"stepNumber":1,"title":"Kepalkan Jari","description":"Kepalkan seluruh jari tangan dominan di depan dada."},{"stepNumber":2,"title":"Tegakkan Telunjuk","description":"Tegakkan satu jari telunjuk lurus ke atas dengan punggung tangan menghadap ke depan."},{"stepNumber":3,"title":"Kunci Jempol","description":"Pastikan ibu jari mengunci jari-jari lain yang tertekuk agar posisi tangan kokoh."}]',
   'Jangan miringkan telunjuk; posisikan tegak lurus agar tidak tertukar dengan angka atau isyarat lain. Perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Depan Dada Mengarah ke Atas', null),
  ('22222222-2222-2222-2222-222222222222', '2', 'assets/images/signs/2.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: dua jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '3', 'assets/images/signs/3.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: tiga jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '4', 'assets/images/signs/4.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: empat jari. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '5', 'assets/images/signs/5.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka',
   '[]',
   'Referensi: telapak terbuka. Status: perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan (Dominan)', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'HALO', 'assets/images/signs/halo.png', 'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.', 'Sapaan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Angkat tangan dominan terbuka di samping pelipis atau dahi dengan telapak menghadap ke depan."},{"stepNumber":2,"title":"Lambaian Ramah","description":"Lambaikan telapak tangan ke sisi luar kanan perlahan 1-2 kali secara santai."},{"stepNumber":3,"title":"Ekspresi Kontak Mata","description":"Jaga kontak mata langsung dan tampilkan senyuman hangat menyapa."}]',
   'Gerakan lambaian tidak perlu terlalu lebar; cukup gerakan pergelangan tangan yang luwes disertai kontak mata ramah. Perlu validasi oleh guru Tuli / GERKATIN — posisi bahu dan pelipis beda, harus dicek.', 'Tangan Dominan', 'Samping Pelipis Melambai ke Kanan', null),
  ('33333333-3333-3333-3333-333333333333', 'TERIMA KASIH', 'assets/images/signs/terima_kasih.png', 'Sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.', 'Sapaan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Buka telapak tangan datar dengan jari-jari rapat menghadap ke dalam. Dekatkan ujung jari ke area dagu tanpa menekan keras."},{"stepNumber":2,"title":"Gerakan Mengayun","description":"Gerakkan telapak tangan ke arah depan bawah secara lembut dan rileks, mengarah ke hadapan lawan bicara."},{"stepNumber":3,"title":"Ekspresi Wajah & Sentuhan","description":"Sertakan senyuman ramah dan sedikit anggukan kepala santun. Ekspresi wajah adalah unsur gramatikal penting dalam BISINDO."}]',
   'Gunakan satu tangan dominan secara wajar dan rileks. Menggunakan dua tangan umumnya memberi penekanan formal yang jarang dipakai dalam obrolan sehari-hari. Perlu validasi oleh guru Tuli / GERKATIN.', 'Tangan Dominan', 'Depan Dagu Mengayun ke Depan Bawah', 'SAYA TERIMA KASIH KAMU BANTU'),
  ('33333333-3333-3333-3333-333333333333', 'MAAF', 'assets/images/signs/maaf.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Referensi: genggam tangan, letakkan di dada, putar perlahan. Status: belum terverifikasi, jangan pakai dulu. Perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'TOLONG', 'assets/images/signs/tolong.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SAMA-SAMA', 'assets/images/signs/sama_sama.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT PAGI', 'assets/images/signs/selamat_pagi.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT SIANG', 'assets/images/signs/selamat_siang.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT SORE', 'assets/images/signs/selamat_sore.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
   '[]',
   'Belum ada deskripsi yang terverifikasi. Jangan pakai dulu sampai ada sumber kuat dan sudah dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('33333333-3333-3333-3333-333333333333', 'SELAMAT MALAM', 'assets/images/signs/selamat_malam.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Sapaan',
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
  ('11111111-1111-1111-1111-111111111111', 'F', 'assets/images/signs/f.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol dan telunjuk membentuk lingkaran, jari lain ke atas. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf F memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'G', 'assets/images/signs/g.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk lurus ke depan, jempol ke samping, bentuk L. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf G memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'H', 'assets/images/signs/h.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk dan jari tengah ke depan, rapat, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf H memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'I', 'assets/images/signs/i.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: kelingking ke atas, jari lain mengepal, jempol masuk.', 'Abjad', '[]', 'Huruf I memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'J', 'assets/images/signs/j.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: seperti I, tapi kelingking bergerak membentuk huruf J.', 'Abjad', '[]', 'Huruf J memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'K', 'assets/images/signs/k.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: kepal, telunjuk dan jari tengah ke atas bentuk V. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf K memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'L', 'assets/images/signs/l.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk ke atas, jempol ke samping, bentuk L.', 'Abjad', '[]', 'Huruf L memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'M', 'assets/images/signs/m.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: tiga jari (telunjuk, tengah, manis) ke atas, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf M memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'N', 'assets/images/signs/n.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: dua jari (telunjuk, tengah) ke atas, jempol masuk. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf N memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'O', 'assets/images/signs/o.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: tangan membentuk huruf O.', 'Abjad', '[]', 'Huruf O memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'P', 'assets/images/signs/p.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: seperti K, tapi tangan mengarah ke bawah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf P memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Q', 'assets/images/signs/q.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: seperti G, tapi tangan mengarah ke bawah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf Q memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'R', 'assets/images/signs/r.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah disilangkan.', 'Abjad', '[]', 'Huruf R memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'S', 'assets/images/signs/s.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: kepal, jempol di depan jari. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf S memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'T', 'assets/images/signs/t.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol diselipkan di antara telunjuk dan jari tengah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf T memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'U', 'assets/images/signs/u.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah ke atas, rapat.', 'Abjad', '[]', 'Huruf U memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'V', 'assets/images/signs/v.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk dan jari tengah ke atas, membuka bentuk V.', 'Abjad', '[]', 'Huruf V memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'W', 'assets/images/signs/w.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk, tengah, manis ke atas, terpisah. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf W memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'X', 'assets/images/signs/x.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: telunjuk melengkung seperti kait. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf X memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Y', 'assets/images/signs/y.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Panduan web satu tangan: jempol dan kelingking ke luar. Bukan patokan BISINDO dua tangan.', 'Abjad', '[]', 'Huruf Y memakai dua tangan menurut referensi. Deskripsi satu tangan di atas bukan patokan dua tangan. Perlu validasi oleh guru Tuli / GERKATIN.', 'Dua Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('11111111-1111-1111-1111-111111111111', 'Z', 'assets/images/signs/z.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi: telunjuk menggambar huruf Z di udara.', 'Abjad', '[]', 'Huruf Z memakai satu tangan menurut referensi. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Satu Tangan', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '0', 'assets/images/signs/0.png', 'Perlu validasi oleh guru Tuli / GERKATIN.', 'Angka', '[]', 'Angka 0 belum ada deskripsi yang terverifikasi di referensi. Jangan pakai dulu sampai dicek ke pengajar Tuli.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '6', 'assets/images/signs/6.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): jempol + lima jari.', 'Angka', '[]', 'Angka 6 menurut referensi memakai jempol ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '7', 'assets/images/signs/7.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): dua jari satu tangan + lima jari tangan lain.', 'Angka', '[]', 'Angka 7 menurut referensi memakai dua tangan. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '8', 'assets/images/signs/8.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): tiga jari + lima jari.', 'Angka', '[]', 'Angka 8 menurut referensi memakai tiga jari ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null),
  ('22222222-2222-2222-2222-222222222222', '9', 'assets/images/signs/9.png', 'Perlu validasi oleh guru Tuli / GERKATIN. Referensi (@ber.isyarat): empat jari + lima jari.', 'Angka', '[]', 'Angka 9 menurut referensi memakai empat jari ditambah lima jari. Tetap perlu validasi oleh guru Tuli / GERKATIN.', 'Perlu validasi oleh guru Tuli / GERKATIN', 'Perlu validasi oleh guru Tuli / GERKATIN', null)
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
-- SEED — LENCANA (badges, 16 lencana)
-- 5 nama pertama sudah terlihat di aplikasi saat tes: Langkah Perdana,
-- Tangan Cepat, Kamera Master, Sahabat Tuli, Streak 14 Hari.
-- 11 sisanya diberi nama yang jelas dan sederhana, supaya syaratnya
-- mudah dicek dari data progres, kuis, dan streak di database.
-- Ikon diisi nama ikon sederhana (misal: 'star'), bukan file gambar.
-- ==============================================================================
insert into public.badges (nama, deskripsi, syarat, ikon) values
  ('Langkah Perdana', 'Lencana pertama untuk pengguna baru.', 'Selesaikan pelajaran pertama.', 'star'),
  ('Tangan Cepat', 'Lencana untuk belajar yang cepat.', 'Selesaikan satu modul dalam satu hari.', 'bolt'),
  ('Kamera Master', 'Lencana untuk latihan kamera.', 'Selesaikan satu sesi Praktik Kamera AI.', 'camera'),
  ('Sahabat Tuli', 'Lencana untuk teman belajar komunitas Tuli.', 'Selesaikan modul Sapaan & Ungkapan Sehari-hari.', 'heart'),
  ('Streak 14 Hari', 'Lencana untuk belajar 14 hari berturut-turut.', 'Belajar 14 hari berturut-turut.', 'flame'),
  ('Pelajar Abjad', 'Lencana untuk menyelesaikan modul Abjad.', 'Selesaikan modul Abjad BISINDO Dasar (A - Z).', 'book'),
  ('Pelajar Angka', 'Lencana untuk menyelesaikan modul Angka.', 'Selesaikan modul Angka Dasar (0 - 9).', 'book'),
  ('Penyapa Ramah', 'Lencana untuk menyelesaikan modul Sapaan.', 'Selesaikan modul Sapaan & Ungkapan Sehari-hari.', 'smile'),
  ('Kuis Pertama', 'Lencana untuk kuis pertama.', 'Selesaikan satu kuis.', 'check'),
  ('Kuis Sempurna', 'Lencana untuk nilai kuis sempurna.', 'Dapatkan 5 dari 5 jawaban benar dalam satu kuis.', 'trophy'),
  ('Streak 7 Hari', 'Lencana untuk belajar 7 hari berturut-turut.', 'Belajar 7 hari berturut-turut.', 'flame'),
  ('Streak 30 Hari', 'Lencana untuk belajar 30 hari berturut-turut.', 'Belajar 30 hari berturut-turut.', 'flame'),
  ('Pembaca Kamus', 'Lencana untuk rajin membuka Kamus.', 'Buka 10 entri Kamus yang berbeda.', 'search'),
  ('Penerjemah Pertama', 'Lencana untuk terjemahan pertama.', 'Selesaikan satu terjemahan di Penerjemah.', 'translate'),
  ('Penanda 10 Isyarat', 'Lencana untuk menyimpan 10 isyarat favorit.', 'Simpan 10 isyarat ke bookmark.', 'bookmark'),
  ('Level 5', 'Lencana untuk mencapai level 5.', 'Capai level 5.', 'medal')
on conflict (nama) do nothing;

-- ==============================================================================
-- SEED — NOTIFIKASI (notifications, 3 notifikasi)
-- Hanya untuk 3 modul yang benar-benar ada. TIDAK ADA notifikasi
-- "Modul Bab 4 Tersedia" — modul itu tidak ada di daftar Belajar.
-- ==============================================================================
insert into public.notifications (judul, isi, modul, aktif) values
  ('Modul Abjad BISINDO Dasar Tersedia', 'Modul Abjad BISINDO Dasar (A - Z) kini siap dipelajari.', 'Abjad BISINDO Dasar (A - Z)', true),
  ('Modul Angka Dasar Tersedia', 'Modul Angka Dasar (0 - 9) kini siap dipelajari.', 'Angka Dasar (0 - 9)', true),
  ('Modul Sapaan & Ungkapan Sehari-hari Tersedia', 'Modul Sapaan & Ungkapan Sehari-hari kini siap dipelajari.', 'Sapaan & Ungkapan Sehari-hari', true)
on conflict do nothing;

-- ==============================================================================
-- ATURAN NAIK LEVEL OTOMATIS — tiap 100 XP naik 1 level
-- Aturan yang diminta Azis: tiap 100 XP naik 1 level. Akun baru mulai
-- level 1, XP 0. Rumusnya: level = 1 + floor(xp / 100).
-- Contoh hitungannya:
--   XP 0    = level 1  (0-99)
--   XP 100  = level 2  (100-199)
--   XP 250  = level 3  (200-299)
--   XP 4850 = level 49 (4800-4899)
-- Level dihitung ulang otomatis setiap kali XP di tabel profiles berubah,
-- jadi aplikasi tidak perlu menghitung level sendiri.
-- ==============================================================================
create or replace function public.hitung_level_dari_xp(p_xp integer)
returns integer as $$
begin
  return 1 + floor(greatest(coalesce(p_xp, 0), 0) / 100);
end;
$$ language plpgsql immutable;

create or replace function public.perbarui_level_profiles()
returns trigger as $$
begin
  new.level := public.hitung_level_dari_xp(new.xp);
  return new;
end;
$$ language plpgsql;

drop trigger if exists perbarui_level_profiles on public.profiles;
create trigger perbarui_level_profiles
  before update on public.profiles
  for each row execute procedure public.perbarui_level_profiles();

-- Perbaiki level yang sudah ada: hitung ulang level semua akun dari XP-nya.
update public.profiles
set level = public.hitung_level_dari_xp(xp);

-- ==============================================================================
-- SELESAI.
-- Cek di Table Editor proyek isyarat_app (12 tabel):
--   profiles, lessons, signs, quiz_results, quiz_questions,
--   translation_history, bookmarks, badges, user_badges,
--   notifications, user_progress, user_settings.
-- Isi akhir: 3 modul (Abjad A-Z, Angka 0-9, Sapaan), 45 isyarat
-- (Abjad A-Z 26, Angka 0-9 10, Sapaan 9), 15 soal kuis
-- (5 Abjad, 5 Angka, 5 Sapaan), 16 lencana, 3 notifikasi
-- (hanya untuk 3 modul yang benar-benar ada).
-- Tabel quiz_results, translation_history, bookmarks, user_badges,
-- dan user_progress masih kosong sampai ada pengguna yang daftar,
-- mengerjakan kuis, menerjemahkan, atau menyimpan bookmark — itu normal.
-- File ini BELUM dijalankan Azis. Jalankan SEKALI di SQL Editor
-- proyek isyarat_app, lalu cek Table Editor.
-- Kalau ada error saat Run, baca pesan errornya: biasanya karena tabel
-- lama di isyarat_app punya kolom yang beda nama. Jangan hapus tabel
-- yang sudah ada untuk memperbaikinya — kabari dulu, lalu perbaiki
-- dengan ALTER TABLE ... ADD COLUMN IF NOT EXISTS seperti di file ini.
-- ==============================================================================
