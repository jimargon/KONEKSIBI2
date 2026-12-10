-- ==============================================================================
-- SKEMA DATABASE DEMO: KONEKSIBI (Kamus Isyarat BISINDO)
-- Proyek Supabase: isyarat_app
-- File ini BARU, dan TIDAK mengubah file supabase_schema.sql yang lama.
-- Versi lengkap: 12 tabel, 45 isyarat, 45+ pelajaran (3 modul),
-- 15 soal kuis, 12 lencana, 4 notifikasi. Semua data aplikasi ada di database,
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
-- FILE INI SUDAH DIJALANKAN Azis (4 Desember 2026, malam, hasil:
-- "Success. No rows returned"). Kalau file ini dijalankan ulang,
-- isinya aman (lihat AMAN DIJALANKAN ULANG di bawah). Atau jalankan
-- HANYA bagian UPDATE LINK STORAGE di akhir file, supaya link lama
-- diganti jadi link Supabase Storage. Tabel quiz_results,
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
--    ATURAN STREAK (kata Azis): streak bertambah 1 kalau belajar di hari
--    berikutnya secara berturut-turut. Kalau ada 1 hari yang terlewat
--    tanpa belajar, streak kembali ke 0. Kolom streak default 0.
--    Tidak ada trigger streak di file ini — aturannya dijalankan aplikasi
--    saat pengguna menyelesaikan pelajaran/kuis hari itu.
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
--    ATURAN XP KUIS (kata Azis): jawaban benar = 10 XP. Kuis 5 soal,
--    kalau 5/5 benar = 50 XP. XP ini yang menaikkan level (tiap 100 XP
--    naik 1 level, lihat fungsi hitung_level_dari_xp di akhir file).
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
--     Isinya 4 template notifikasi "pertama kali" dari database:
--     selamat datang, pertama kali selesai kuis, pertama kali selesai
--     modul, pertama kali kuis sempurna. Aplikasi menampilkan
--     masing-masing notifikasi ini sekali, saat kejadiannya pertama
--     kali terjadi untuk pengguna itu.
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
-- SEED — LENCANA (badges, 12 lencana)
-- Hanya lencana yang syaratnya jelas dari namanya. Lencana yang syaratnya
-- tidak jelas DIHAPUS (Tangan Cepat, Kamera Master, Sahabat Tuli,
-- Pembaca Kamus, Penanda 10 Isyarat, Level 5).
-- 9 lencana yang disisakan + 3 lencana "pertama kali" baru (Modul Pertama
-- Selesai, Penerjemah Pertama, Bookmark Pertama). 4 lencana "pertama kali"
-- di sini cocok dengan 4 notifikasi di bawah (selamat datang, pertama kali
-- selesai kuis, pertama kali selesai modul, pertama kali kuis sempurna).
-- Ikon diisi nama ikon sederhana (misal: 'star'), bukan file gambar.
-- ==============================================================================
insert into public.badges (nama, deskripsi, syarat, ikon) values
  ('Langkah Perdana', 'Lencana pertama kali daftar dan mulai belajar.', 'Daftar pertama kali dan selesaikan pelajaran pertama.', 'star'),
  ('Pelajar Abjad', 'Lencana untuk menyelesaikan modul Abjad.', 'Selesaikan modul Abjad BISINDO Dasar (A - Z).', 'book'),
  ('Pelajar Angka', 'Lencana untuk menyelesaikan modul Angka.', 'Selesaikan modul Angka Dasar (0 - 9).', 'book'),
  ('Penyapa Ramah', 'Lencana untuk menyelesaikan modul Sapaan.', 'Selesaikan modul Sapaan & Ungkapan Sehari-hari.', 'smile'),
  ('Modul Pertama Selesai', 'Lencana pertama kali menyelesaikan satu modul.', 'Selesaikan satu modul pertama kali (modul mana saja).', 'flag'),
  ('Kuis Pertama', 'Lencana pertama kali menyelesaikan satu kuis.', 'Selesaikan satu kuis pertama kali, walaupun ada jawaban yang salah.', 'check'),
  ('Kuis Sempurna', 'Lencana pertama kali mendapat nilai kuis sempurna.', 'Dapatkan 5 dari 5 jawaban benar dalam satu kuis, pertama kali.', 'trophy'),
  ('Penerjemah Pertama', 'Lencana pertama kali memakai Penerjemah.', 'Pakai Penerjemah pertama kali (satu terjemahan selesai).', 'translate'),
  ('Bookmark Pertama', 'Lencana pertama kali menyimpan isyarat ke bookmark.', 'Simpan satu isyarat pertama kali ke bookmark.', 'bookmark'),
  ('Streak 7 Hari', 'Lencana untuk belajar 7 hari berturut-turut.', 'Belajar 7 hari berturut-turut.', 'flame'),
  ('Streak 14 Hari', 'Lencana untuk belajar 14 hari berturut-turut.', 'Belajar 14 hari berturut-turut.', 'flame'),
  ('Streak 30 Hari', 'Lencana untuk belajar 30 hari berturut-turut.', 'Belajar 30 hari berturut-turut.', 'flame')
on conflict (nama) do nothing;

-- ==============================================================================
-- SEED — NOTIFIKASI (notifications, 4 notifikasi "pertama kali")
-- 4 template notifikasi dari database, cocok dengan 4 lencana
-- "pertama kali" di atas. TIDAK ADA notifikasi "Modul Bab 4 Tersedia"
-- — modul itu tidak ada di daftar Belajar.
-- PENTING: sebelum insert, hapus dulu baris duplikat per judul (simpan
-- baris yang pertama dibuat). File ini pernah dijalankan dua kali
-- sebelum ada batas unik di judul, jadi tabel bisa berisi template
-- yang sama lebih dari sekali — itu sumber lonceng 9 notifikasi.
delete from public.notifications a
using public.notifications b
where a.judul = b.judul
  and a.ctid > b.ctid;
-- Batas unik judul notifikasi: tanpa ini, menjalankan file ini dua kali
-- menyisipkan template yang sama dua kali (itu yang membuat lonceng
-- menampilkan 9 notifikasi dari 4 template yang berulang). Index ini
-- dibuat SETELAH duplikat dihapus di atas, supaya tidak gagal.
create unique index if not exists ux_notifications_judul
  on public.notifications (judul);
insert into public.notifications (judul, isi, modul, aktif) values
  ('Selamat Datang di KONEKSIBI', 'Selamat datang di KONEKSIBI! Yuk mulai belajar Bahasa Isyarat BISINDO, mulai dari Abjad, Angka, dan Sapaan.', null, true),
  ('Kuis Pertama Selesai', 'Selamat! Kamu sudah menyelesaikan kuis pertamamu. Tidak apa-apa kalau ada jawaban yang salah, terus belajar ya.', null, true),
  ('Modul Pertama Selesai', 'Selamat! Kamu sudah menyelesaikan modul pertamamu. Lanjutkan ke modul berikutnya.', null, true),
  ('Kuis Sempurna!', 'Hebat! Kamu mendapatkan nilai sempurna 5 dari 5 di kuis. Pertahankan ya.', null, true),
  -- Template per lencana (ditambah 6 Des 2026, ronde 6) — aplikasi hanya
  -- menampilkan template ini kalau lencananya sudah didapat (sekali untuk
  -- tiap prestasi, tanpa duplikat — judul unik). Jalankan ulang file ini
  -- di SQL Editor supaya template baru ini masuk ke tabel notifications.
  ('Pelajar Abjad', 'Selamat! Lencana "Pelajar Abjad" terbuka — kamu sudah menyelesaikan modul Abjad.', null, true),
  ('Pelajar Angka', 'Selamat! Lencana "Pelajar Angka" terbuka — kamu sudah menyelesaikan modul Angka.', null, true),
  ('Penyapa Ramah', 'Selamat! Lencana "Penyapa Ramah" terbuka — kamu sudah menyelesaikan modul Sapaan.', null, true),
  ('Langkah Perdana', 'Selamat! Lencana "Langkah Perdana" terbuka — kamu sudah mulai belajar.', null, true),
  ('Bookmark Pertama', 'Selamat! Lencana "Bookmark Pertama" terbuka — kamu sudah menyimpan isyarat pertamamu.', null, true),
  ('Penerjemah Pertama', 'Selamat! Lencana "Penerjemah Pertama" terbuka — kamu sudah memakai Penerjemah.', null, true),
  ('Streak 7 Hari', 'Hebat! Kamu sudah belajar 7 hari berturut-turut.', null, true),
  ('Streak 14 Hari', 'Hebat! Kamu sudah belajar 14 hari berturut-turut.', null, true),
  ('Streak 30 Hari', 'Luar biasa! Kamu sudah belajar 30 hari berturut-turut.', null, true),
  -- Template berbasis hitungan (ditambah 7 Des 2026, ronde 7) — untuk
  -- capaian kedua dan seterusnya, yang sebelumnya tidak punya template
  -- sama sekali (lembar notifikasi hanya kenal "pertama kali" + per
  -- lencana). Aplikasi menampilkan template ini sekali tiap capaian
  -- tercapai (judul unik). Jalankan ulang file ini di SQL Editor supaya
  -- template baru ini masuk ke tabel notifications.
  ('Modul Kedua Selesai', 'Selamat! Kamu sudah menyelesaikan modul keduamu. Satu lagi menuju semua modul selesai.', null, true),
  ('Semua Modul Selesai', 'Luar biasa! Semua modul sudah selesai. Kamu sudah menguasai Abjad, Angka, dan Sapaan.', null, true),
  ('Kuis Harian Selesai', 'Selamat! Kamu sudah menyelesaikan kuis harian hari ini.', null, true),
  ('Kuis ke-10 Selesai', 'Hebat! Kamu sudah menyelesaikan 10 kuis. Terus pertahankan semangat belajarmu.', null, true)
on conflict (judul) do nothing;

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
-- Cek di Table Editor proyek isyarat_app (12 tabel):
--   profiles, lessons, signs, quiz_results, quiz_questions,
--   translation_history, bookmarks, badges, user_badges,
--   notifications, user_progress, user_settings.
-- Isi akhir: 3 modul (Abjad A-Z, Angka 0-9, Sapaan), 45 isyarat
-- (Abjad A-Z 26, Angka 0-9 10, Sapaan 9), 15 soal kuis
-- (5 Abjad, 5 Angka, 5 Sapaan), 12 lencana, 4 notifikasi
-- (4 template notifikasi "pertama kali" dari database).
-- Tabel quiz_results, translation_history, bookmarks, user_badges,
-- dan user_progress masih kosong sampai ada pengguna yang daftar,
-- mengerjakan kuis, menerjemahkan, atau menyimpan bookmark — itu normal.
-- File ini SUDAH dijalankan Azis (4 Desember 2026). Kalau dijalankan
-- ulang, isinya aman. Atau jalankan HANYA bagian UPDATE LINK STORAGE
-- di akhir file, supaya link lama diganti jadi link Storage.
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
-- Perbaikan: HAPUS dulu policy lama untuk 4 tabel yang ditulis aplikasi
-- (profiles, quiz_results, user_badges, user_progress), lalu BUAT ULANG
-- tanpa pengecekan. Aman dijalankan ulang: DROP ... IF EXISTS tidak error
-- kalau policy-nya memang belum ada.
-- Catatan: tabel notifications hanya dibaca aplikasi (4 template), jadi
-- tidak butuh policy insert. Tabel lessons/signs/quiz_questions/badges
-- hanya dibaca aplikasi, isinya diubah lewat SQL Editor.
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

drop policy if exists "Pengguna dapat membaca lencana sendiri" on public.user_badges;
drop policy if exists "Pengguna dapat menyimpan lencana sendiri" on public.user_badges;
create policy "Pengguna dapat membaca lencana sendiri"
  on public.user_badges for select using (auth.uid() = user_id);
create policy "Pengguna dapat menyimpan lencana sendiri"
  on public.user_badges for insert with check (auth.uid() = user_id);

drop policy if exists "Pengguna dapat membaca progres sendiri" on public.user_progress;
drop policy if exists "Pengguna dapat menyimpan progres sendiri" on public.user_progress;
drop policy if exists "Pengguna dapat memperbarui progres sendiri" on public.user_progress;
create policy "Pengguna dapat membaca progres sendiri"
  on public.user_progress for select using (auth.uid() = user_id);
create policy "Pengguna dapat menyimpan progres sendiri"
  on public.user_progress for insert with check (auth.uid() = user_id);
create policy "Pengguna dapat memperbarui progres sendiri"
  on public.user_progress for update using (auth.uid() = user_id);

-- ==============================================================================
-- PERBAIKAN RONDE 4 (6 Desember 2026) — hasil retest ronde 3.
-- Bagian ini HARUS ikut dijalankan (jalankan ulang seluruh file ini di
-- SQL Editor proyek isyarat_app). Isinya fungsi RPC tambah_xp (item 1:
-- layar hasil kuis lambat ~15 detik). Dua hal lain sudah beres di file
-- ini tanpa tambahan di sini:
--   * Batas unik (user_id, badge_id) di user_badges SUDAH ADA di bagian
--     INDEKS ANTI-DUPLIKAT di atas (ux_user_badges_user_badge) — upsert
--     "beri lencana sekali saja" di aplikasi memakainya.
--   * Perbaikan URL video TERIMA KASIH (item 4) sudah di atas, di baris
--     video_url TERIMA KASIH (spasi -> garis bawah).
-- Aman dijalankan ulang: create or replace, grant yang sama.
-- ==============================================================================

-- -----------------------------------------------------------------------------
-- Fungsi RPC tambah_xp(p_xp) — tambah XP + streak secara atomik.
--    Sebelumnya aplikasi menghitung XP lewat loop baca-update-verifikasi-
--    ulangi (sampai 7 kali bolak-balik ke database), itu salah satu
--    penyebab layar hasil kuis menunggu ~15 detik. Sekarang satu
--    panggilan RPC melakukan semuanya di dalam database:
--      * baca XP + streak + tanggal belajar terakhir pengguna,
--      * streak +1 kalau belajar di hari berikutnya berturut-turut,
--        tetap kalau sudah belajar hari ini, kembali ke 1 kalau ada
--        hari yang terlewat,
--      * XP ditambah, level dihitung ulang (1 + floor(xp/100)),
--      * tanggal belajar terakhir disimpan di kolom progres.
--    Mengembalikan satu baris: xp, level, streak (yang baru).
--    security definer: fungsi berjalan dengan hak pemilik supaya baca
--    + tulis terjadi dalam satu transaksi; tetap hanya menyentuh
--    baris milik pengguna yang memanggil (auth.uid()).
--    PERBAIKAN RONDE 10 (10 Des 2026) — rekor streak: sebelumnya
--    tidak ada angka rekor yang tersimpan di mana pun; Profil
--    menampilkan "Rekor" = streak SAAT INI, jadi saat streak reset
--    karena jeda hari (2 -> 1), rekor ikut turun (2 -> 1) — padahal
--    rekor tidak boleh pernah turun. Sekarang fungsi ini juga menjaga
--    best_streak di kolom progres: best_streak = max(best_streak
--    lama, streak baru). Jeda hari yang sah tetap me-reset streak ke
--    1, tapi best_streak tetap. Fungsi mengembalikan kolom keempat
--    best_streak; karena tipe kembalian berubah, fungsi lama di-DROP
--    dulu baru dibuat lagi (DROP + CREATE dalam file ini, aman
--    dijalankan ulang).
-- -----------------------------------------------------------------------------
drop function if exists public.tambah_xp(integer);
create function public.tambah_xp(p_xp integer)
returns table (xp integer, level integer, streak integer, best_streak integer)
language plpgsql
security definer
as $$
declare
  v_xp integer;
  v_streak integer;
  v_best integer;
  v_last date;
  v_today date := current_date;
begin
  select p.xp, p.streak,
         (p.progres ->> 'last_study_date')::date,
         coalesce((p.progres ->> 'best_streak')::int, 0)
    into v_xp, v_streak, v_last, v_best
    from public.profiles p
   where p.id = auth.uid();

  if not found then
    -- Profil belum ada (akun baru yang baris profilnya belum sempat
    -- dibuat): buat dulu, lalu tambah XP di atas nilai awal.
    insert into public.profiles (id, xp, level, streak, progres)
    values (auth.uid(), 0, 1, 0, '{}'::jsonb)
    on conflict (id) do nothing;
    v_xp := 0;
    v_streak := 0;
    v_best := 0;
    v_last := null;
  end if;

  if v_last is null or v_today - v_last > 1 then
    v_streak := 1;
  elsif v_today - v_last = 1 then
    v_streak := v_streak + 1;
  end if;
  -- Rekor tidak pernah turun: hanya naik kalau streak baru
  -- melampaui rekor lama.
  v_best := greatest(v_best, v_streak);
  v_xp := v_xp + p_xp;

  update public.profiles
     set xp = v_xp,
         level = public.hitung_level_dari_xp(v_xp),
         streak = v_streak,
         progres = jsonb_set(
           jsonb_set(
             coalesce(progres, '{}'::jsonb),
             '{last_study_date}',
             to_jsonb(v_today::text)
           ),
           '{best_streak}',
           to_jsonb(v_best)
         )
   where id = auth.uid();

  return query
    select v_xp, public.hitung_level_dari_xp(v_xp), v_streak, v_best;
end;
$$;

grant execute on function public.tambah_xp(integer) to authenticated;
