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
