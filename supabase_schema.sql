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
  -- Panduan gerak per isyarat (bukan satu panduan untuk semua isyarat).
  -- Diisi seed di bawah dari data bawaan aplikasi
  -- (lib/data/repositories/lesson_repository.dart).
  langkah_panduan jsonb,               -- [{stepNumber, title, description}]
  perhatian_khusus text,
  tipe_tangan text,
  arah_gerak text,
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
-- CEGAH DUPLIKAT: satu pelajaran hanya boleh ada sekali per (kategori,
-- judul), dan satu isyarat hanya sekali per (lesson_id, label). Kalau
-- pembuatan indeks di bawah gagal di database yang sudah berjalan,
-- artinya sudah ada baris ganda di sana: hapus dulu baris gandanya
-- (sisakan satu per kunci di atas), lalu jalankan skrip ini lagi.
-- ==============================================================================
-- Kalau database sudah dibuat dari skrip versi lama, kolom panduan di
-- bawah belum ada di tabel signs. ALTER ini menambahkannya tanpa
-- menghapus data lama (aman dijalankan ulang).
alter table public.signs add column if not exists langkah_panduan jsonb;
alter table public.signs add column if not exists perhatian_khusus text;
alter table public.signs add column if not exists tipe_tangan text;
alter table public.signs add column if not exists arah_gerak text;

create unique index if not exists ux_lessons_kategori_judul
  on public.lessons (kategori, judul);
create unique index if not exists ux_signs_lesson_label
  on public.signs (lesson_id, label);

-- ==============================================================================
-- SEED DATA AWAL BISINDO
-- ==============================================================================
-- Deskripsi dan langkah di bawah ini disalin dari data bawaan aplikasi
-- (lib/data/repositories/lesson_repository.dart) dan sesuai
-- docs/BISINDO_REFERENCE.md. Semuanya masih perlu validasi guru Tuli
-- sebelum dijadikan patokan akhir. Jangan menambah isyarat baru di sini
-- dengan deskripsi karangan sendiri.

insert into public.lessons (id, kategori, judul, urutan) values
  ('11111111-1111-1111-1111-111111111111', 'Abjad', 'Abjad BISINDO Dasar (A - E)', 1),
  ('22222222-2222-2222-2222-222222222222', 'Angka', 'Angka Dasar (1 - 5)', 2),
  ('33333333-3333-3333-3333-333333333333', 'Percakapan', 'Sapaan & Ungkapan Sehari-hari', 3)
on conflict (id) do nothing;

insert into public.signs (lesson_id, label, gambar_url, deskripsi_gerakan, kategori, langkah_panduan, perhatian_khusus, tipe_tangan, arah_gerak) values
  ('11111111-1111-1111-1111-111111111111', 'A', 'assets/images/signs/a.png', 'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Kepalkan kedua tangan setinggi dada secara sejajar menghadap ke depan."},{"stepNumber":2,"title":"Bentuk Huruf A","description":"Satukan kedua ujung ibu jari (jempol) ke arah atas sehingga membentuk segitiga huruf A khas BISINDO."},{"stepNumber":3,"title":"Kerapian Gerak","description":"Pastikan jari-jemari lainnya tetap mengepal rapi dan posisi tangan tidak menutupi wajah."}]',
   'BISINDO umumnya menggunakan dua tangan untuk abjad A. Pastikan kedua ujung jempol bertemu presisi tanpa bergetar.', 'Dua Tangan', 'Depan Dada, Satukan Jempol ke Atas'),
  ('11111111-1111-1111-1111-111111111111', 'B', 'assets/images/signs/b.png', 'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Angkat tangan dominan setinggi dada dengan telapak tangan menghadap ke depan."},{"stepNumber":2,"title":"Susunan Jari","description":"Rapatkan dan tegakkan empat jari (telunjuk hingga kelingking) lurus ke atas."},{"stepNumber":3,"title":"Tekuk Ibu Jari","description":"Tekuk ibu jari melintang di depan telapak tangan tanpa menutupi pangkal empat jari lainnya."}]',
   'Ibu jari ditekuk rapi di depan telapak tangan. Jaga keempat jari tetap lurus dan tidak renggang.', 'Satu Tangan (Dominan)', 'Tangan Tegak Menghadap Depan'),
  ('11111111-1111-1111-1111-111111111111', 'C', 'assets/images/signs/c.png', 'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.', 'Abjad',
   '[{"stepNumber":1,"title":"Posisi Tangan","description":"Posisikan tangan dominan di depan dada menghadap sedikit menyamping."},{"stepNumber":2,"title":"Membentuk Huruf C","description":"Lengkungkan keempat jari dan ibu jari saling berhadapan menyerupai huruf C."},{"stepNumber":3,"title":"Kelengkungan Presisi","description":"Pastikan celah lengkungan terlihat jelas oleh lawan bicara."}]',
   'Bentuk kurva harus cukup lebar sehingga menyerupai setengah lingkaran yang terbaca jelas.', 'Satu Tangan (Dominan)', 'Lengkungan Telapak Menghadap Depan'),
  ('22222222-2222-2222-2222-222222222222', '1', 'assets/images/signs/1.png', 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.', 'Angka',
   '[{"stepNumber":1,"title":"Kepalkan Jari","description":"Kepalkan seluruh jari tangan dominan di depan dada."},{"stepNumber":2,"title":"Tegakkan Telunjuk","description":"Tegakkan satu jari telunjuk lurus ke atas dengan punggung tangan menghadap ke depan."},{"stepNumber":3,"title":"Kunci Jempol","description":"Pastikan ibu jari mengunci jari-jari lain yang tertekuk agar posisi tangan kokoh."}]',
   'Jangan miringkan telunjuk; posisikan tegak lurus agar tidak tertukar dengan angka atau isyarat lain.', 'Satu Tangan (Dominan)', 'Depan Dada Mengarah ke Atas'),
  ('33333333-3333-3333-3333-333333333333', 'HALO', 'assets/images/signs/halo.png', 'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.', 'Percakapan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Angkat tangan dominan terbuka di samping pelipis atau dahi dengan telapak menghadap ke depan."},{"stepNumber":2,"title":"Lambaian Ramah","description":"Lambaikan telapak tangan ke sisi luar kanan perlahan 1-2 kali secara santai."},{"stepNumber":3,"title":"Ekspresi Kontak Mata","description":"Jaga kontak mata langsung dan tampilkan senyuman hangat menyapa."}]',
   'Gerakan lambaian tidak perlu terlalu lebar; cukup gerakan pergelangan tangan yang luwes disertai kontak mata ramah.', 'Tangan Dominan', 'Samping Pelipis Melambai ke Kanan'),
  ('33333333-3333-3333-3333-333333333333', 'TERIMA KASIH', 'assets/images/signs/terima_kasih.png', 'Sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.', 'Percakapan',
   '[{"stepNumber":1,"title":"Posisi Awal","description":"Buka telapak tangan datar dengan jari-jari rapat menghadap ke dalam. Dekatkan ujung jari ke area dagu tanpa menekan keras."},{"stepNumber":2,"title":"Gerakan Mengayun","description":"Gerakkan telapak tangan ke arah depan bawah secara lembut dan rileks, mengarah ke hadapan lawan bicara."},{"stepNumber":3,"title":"Ekspresi Wajah & Sentuhan","description":"Sertakan senyuman ramah dan sedikit anggukan kepala santun. Ekspresi wajah adalah unsur gramatikal penting dalam BISINDO."}]',
   'Gunakan satu tangan dominan secara wajar dan rileks. Menggunakan dua tangan umumnya memberi penekanan formal yang jarang dipakai dalam obrolan sehari-hari.', 'Tangan Dominan', 'Depan Dagu Mengayun ke Depan Bawah')
on conflict (lesson_id, label) do update set
  langkah_panduan = excluded.langkah_panduan,
  perhatian_khusus = excluded.perhatian_khusus,
  tipe_tangan = excluded.tipe_tangan,
  arah_gerak = excluded.arah_gerak;

