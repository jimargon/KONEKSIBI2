# KONEKSIBI

Aplikasi Pembelajaran dan Penerjemah Bahasa Isyarat BISINDO (Flutter Android).

Nama paket: `isyarat` — versi 1.0.0+1.

## Fitur

- **Belajar**: pelajaran Abjad, Angka, dan Sapaan sehari-hari.
- **Kamus**: cari isyarat, lihat detail gerakan, simpan isyarat favorit.
- **Penerjemah**: kamera + deteksi gerakan tangan, hasil kata masuk ke kalimat.
- **Latihan kamera**: latihan gerakan dengan panduan kerangka tangan.
- **Kuis**: 5 soal per sesi, 3 nyawa, 20 XP per jawaban benar.
- **Profil**: XP, level, streak, lencana, dan pengaturan aplikasi.
- **Login**: lewat Supabase, kalau tidak ada Supabase aplikasi jalan mode lokal.

Tema awal aplikasi tidak diubah dalam perbaikan ini.

## Cara jalan

Butuh Flutter SDK ^3.13.5.

```sh
flutter pub get
flutter run
```

Jalan tanpa Supabase (mode lokal, pakai SQLite di HP):

```sh
flutter run
```

Jalan dengan Supabase:

```sh
flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=xxx
```

Ganti `xxx` dengan URL dan kunci dari dashboard Supabase kamu. Jangan taruh kunci asli di GitHub.

## Database

- Lokal: SQLite `konekibi.db` di HP, untuk pelajaran, kamus, dan hasil kuis.
- Online: Supabase. Jalankan file `supabase_schema.sql` di SQL Editor Supabase.
  File itu membuat tabel `profiles`, `lessons`, `signs`, dan `quiz_results`,
  lengkap dengan trigger buat profil baru dan contoh data A, B, C, 1, HALO, TERIMA KASIH.

## Aset yang masih kurang

- `assets/images/signs/a.png`, `b.png`, `c.png`, `1.png`, `halo.png`, `terima_kasih.png`
  belum ada di repo. Gambar-gambar itu disebut di `supabase_schema.sql`.
- `assets/model/` masih kosong. Folder ini untuk file model AI kalau sudah ada.

Lihat `assets/images/signs/README.md` untuk daftar lengkapnya.

## Catatan jujur soal deteksi gerakan

Saat ini deteksi gerakan di `lib/data/services/gesture_detection_service.dart`
 masih simulasi: kerangka tangan dibuat dari rumus, dan nilai cocok naik sendiri
 sampai lewat batas. Itu bukan pembacaan tangan asli dari kamera.

Untuk deteksi asli, perlu model MediaPipe / TFLite dan data latih gerakan BISINDO.
 Sampai model itu ada, jangan anggap nilai cocok di layar sebagai hasil deteksi asli.
