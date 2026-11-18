-- ==============================================================================
-- SKEMA DATABASE SUPABASE: ISYARAT (BISINDO)
-- Tempel dan jalankan skrip ini di SQL Editor dashboard Supabase Anda.
-- ==============================================================================

-- 1. Tabel Profil Pengguna (Sinkronisasi dengan auth.users Supabase)
create table if not exists public.profiles (
  id uuid references auth.users on delete cascade primary key,
  nama text not null,
  email text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Trigger otomatis membuat profile saat registrasi baru via Supabase Auth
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

-- 2. Tabel Materi Pelajaran (Lessons)
create table if not exists public.lessons (
  id uuid default gen_random_uuid() primary key,
  kategori text not null,               -- 'Abjad', 'Angka', 'Percakapan'
  judul text not null,
  urutan integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 3. Tabel Entri Isyarat & Kamus (Signs)
create table if not exists public.signs (
  id uuid default gen_random_uuid() primary key,
  lesson_id uuid references public.lessons(id) on delete set null,
  label text not null,                  -- Misal: 'A', 'B', 'HALO', 'TERIMA KASIH'
  gambar_url text not null,
  deskripsi_gerakan text not null,
  kategori text default 'Umum',
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 4. Tabel Hasil Kuis & Latihan (Results)
create table if not exists public.quiz_results (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  lesson_id uuid references public.lessons(id) on delete cascade not null,
  skor integer not null default 0,
  total_soal integer not null default 0,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==============================================================================
-- KEAMANAN: Row Level Security (RLS)
-- ==============================================================================

alter table public.profiles enable row level security;
alter table public.lessons enable row level security;
alter table public.signs enable row level security;
alter table public.quiz_results enable row level security;

-- Policies Profiles
create policy "Pengguna dapat membaca profil sendiri"
  on public.profiles for select
  using (auth.uid() = id);

create policy "Pengguna dapat memperbarui profil sendiri"
  on public.profiles for update
  using (auth.uid() = id);

-- Policies Lessons & Signs (Dapat dibaca oleh semua pengguna terautentikasi)
create policy "Materi dapat dibaca semua pengguna login"
  on public.lessons for select
  using (auth.role() = 'authenticated');

create policy "Kamus dan isyarat dapat dibaca semua pengguna login"
  on public.signs for select
  using (auth.role() = 'authenticated');

-- Policies Quiz Results (Pengguna hanya dapat melihat dan menambah hasil kuis milik sendiri)
create policy "Pengguna dapat membaca hasil kuis sendiri"
  on public.quiz_results for select
  using (auth.uid() = user_id);

create policy "Pengguna dapat menyimpan hasil kuis sendiri"
  on public.quiz_results for insert
  with check (auth.uid() = user_id);

-- ==============================================================================
-- SEED DATA AWAL BISINDO
-- ==============================================================================

insert into public.lessons (id, kategori, judul, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Abjad BISINDO Dasar (A - E)', 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka Dasar (1 - 5)', 2),
  ('33333333-3333-3333-3333-333333333333', 'Percakapan', 'Sapaan & Ungkapan Sehari-hari', 3)
on conflict (id) do nothing;

insert into public.signs (lesson_id, label, gambar_url, deskripsi_gerakan, kategori) values
  ('11111111-1111-1111-1111-111111111111', 'A', 'assets/images/signs/a.png', 'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.', 'Abjad'),
  ('11111111-1111-1111-1111-111111111111', 'B', 'assets/images/signs/b.png', 'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.', 'Abjad'),
  ('11111111-1111-1111-1111-111111111111', 'C', 'assets/images/signs/c.png', 'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.', 'Abjad'),
  ('22222222-2222-2222-2222-222222222222', '1', 'assets/images/signs/1.png', 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.', 'Angka'),
  ('33333333-3333-3333-3333-333333333333', 'HALO', 'assets/images/signs/halo.png', 'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.', 'Percakapan'),
  ('33333333-3333-3333-3333-333333333333', 'TERIMA KASIH', 'assets/images/signs/terima_kasih.png', 'Sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.', 'Percakapan')
on conflict do nothing;

