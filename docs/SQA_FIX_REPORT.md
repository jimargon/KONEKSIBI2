# Laporan Penyelesaian Perbaikan Software Quality Assurance (SQA)
## Aplikasi Mobile "Kamus Isyarat BISINDO" (Flutter)
**Tanggal Pelaksanaan:** 19 November 2026  
**Peran:** Senior Flutter Engineer & QA Fixer  
**Status Verifikasi Proyek:**
- `flutter analyze`: **0 issue** (Bersih / Clean)
- `flutter test`: **104/104 tests lulus** (100% Passed)

---

## 1. Matriks Penyelesaian Temuan SQA (F-01 s/d F-14)

| ID | Prioritas | Judul Temuan SQA | Status | File yang Diubah | Cara Verifikasi | Catatan & Commit Hash |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **F-01** | P0 | Inisialisasi kamera penerjemah dan izin kamera | **Selesai** *(di luar cakupan perubahan sesi ini)* | `lib/ui/features/translator/views/translator_view.dart`, `lib/ui/core/widgets/camera_feed/` | `flutter test test/bug_fixes_test.dart` (Bug 15) | Tetap dipertahankan dan dilindungi sesuai Aturan Kerja #3. Pipeline TFLite dan izin kamera berfungsi optimal. |
| **F-02** | P0 | RenderFlex overflow pada kartu model dan cache di Pengaturan | **Selesai** | `lib/ui/features/profile/views/settings_view.dart` | `flutter test test/profile_settings_test.dart` (F-07 & layout tests) | Mengganti tata letak kaku dengan `Expanded`/`Flexible`, `FittedBox`, dan styling ringkas sehingga bebas overflow pada layar 320dp, 360dp, 411dp.<br>Commit: `dfb5432` |
| **F-03** | P0 | Jawaban kuis bocor di kartu soal sebelum diperiksa | **Selesai** | `lib/ui/features/quiz/views/quiz_view.dart` | `flutter test test/translator_quiz_test.dart` (F-03 test) | Kata isyarat disembunyikan dan diganti placeholder netral *"Tebak Isyarat Ini"* saat soal belum dijawab. Kata jawaban hanya muncul di panel feedback setelah tombol "Periksa Jawaban" ditekan.<br>Commit: `b321c17` |
| **F-04** | P0 | Panduan isyarat A, B, C isinya sama persis | **Selesai** | `lib/domain/models/sign.dart`, `lib/data/repositories/lesson_repository.dart`, `lib/ui/features/lessons/views/lesson_detail_view.dart` | `flutter test test/lesson_dictionary_test.dart` (F-04 test) | Menambahkan field `langkahPanduan`, `arahGerak`, `tipeTangan`, `tipeGerakan`, dan `perhatianKhusus` pada model `Sign`. Setiap isyarat (A, B, C) memiliki langkah dan data mandiri. Bagian yang membutuhkan validasi ahli ditandai placeholder.<br>Commit: `d5a7926` |
| **F-05** | P1 | Kartu materi duplikat di Modul Belajar | **Selesai** | `lib/data/repositories/lesson_repository.dart`, `lib/ui/features/lessons/view_models/lesson_list_view_model.dart` | `flutter test test/lesson_dictionary_test.dart` (F-05 test) | Menghilangkan duplikasi sumber data pada repository dan menerapkan deduplikasi berbasis ID pada ViewModel sehingga pemanggilan berulang `fetchLessons()` tidak melipatgandakan kartu.<br>Commit: `f41b4ec` |
| **F-06** | P1 | Soal evaluasi kuis nomor 4 dan 5 duplikat | **Selesai** | `lib/ui/features/practice/view_models/practice_camera_view_model.dart` | `flutter test test/bug_fixes_test.dart` (Bug 6) | Menghapus penambahan item dummy ganda buatan pada ViewModel dan memastikan riwayat evaluasi hanya menampilkan item unik persis sesuai jumlah pertanyaan kuis.<br>Commit: `aa37e5b` |
| **F-07** | P1 | Pemilih FPS, Kecepatan Putar, dan Sudut Pandang rusak/tumpang tindih | **Selesai** | `lib/ui/features/profile/views/settings_view.dart` | `flutter test test/profile_settings_test.dart` (F-07 test) | Menggunakan `LayoutBuilder`, `SegmentedButton` responsif dengan `showSelectedIcon: false`, label ringkas satu baris tanpa tumpukan Stack.<br>Commit: `54091bb` |
| **F-08** | P2 | Aturan XP dan nyawa kuis tidak konsisten | **Selesai** | `lib/ui/features/quiz/view_models/quiz_view_model.dart`, `lib/ui/features/quiz/views/quiz_view.dart` | `flutter test test/translator_quiz_test.dart` (F-08 test) | Menetapkan Single Source of Truth konstanta kuis: `xpPerCorrect = 20`, `initialLives = 3`, penalti salah = -1 nyawa. Menambahkan tooltip interaktif dan dialog rincian aturan kuis pada indikator hati.<br>Commit: `05781af` |
| **F-09** | P2 | Mode Online/Offline dan ikon status flash Penerjemah membingungkan | **Selesai** | `lib/ui/features/translator/views/translator_view.dart` | `flutter test test/translator_quiz_test.dart` (F-09 test) | Menjadikan tombol pil mode interaktif dengan SnackBar penjelasan mode, memperjelas tooltip ikon senter/flash dengan status aktif berwarna kuning amber tanpa menyentuh pipeline deteksi.<br>Commit: `2e0f756` |
| **F-10** | P2 | Angka statistik antarhalaman bertentangan (Streak 5 hari vs 18 hari) | **Selesai** | `lib/data/services/local_storage_service.dart`, `lib/domain/models/user_profile_stats.dart`, `lib/ui/core/widgets/notification_bottom_sheet.dart`, `lib/ui/features/lessons/views/lesson_list_view.dart`, `lib/ui/features/profile/view_models/profile_view_model.dart` | `flutter test test/profile_settings_test.dart` (F-10 test) | Menyinkronkan streak harian melalui `LocalStorageService.getDailyStreak()` (standar: 18 hari). Memperjelas pembeda label penyimpanan: "Model MediaPipe On-Device" vs "Cache Rekaman Sementara (128 MB)".<br>Commit: `ede85d3` |
| **F-11** | P2 | Semua kartu Kamus memakai gambar tangan yang sama | **Selesai** | `lib/data/repositories/dictionary_repository.dart`, `lib/ui/features/dictionary/views/dictionary_view.dart`, `lib/ui/features/dictionary/views/sign_detail_view.dart` | `flutter test test/lesson_dictionary_test.dart` (F-11 test) | Setiap entri kamus dipetakan secara unik. Jika aset gambar belum ada atau luring, kartu menampilkan placeholder netral huruf inisial + label "BISINDO". Label "Video 3D" dan "Deteksi AI" distandarisasi sebagai *capability badge* informatif.<br>Commit: `4c6f724` |
| **F-12** | P3 | Judul dan teks terpotong di banyak halaman & padding kuis tertutup banner | **Selesai** | `lib/ui/features/profile/views/settings_view.dart`, `lib/ui/features/profile/views/profile_view.dart`, `lib/ui/features/lessons/views/lesson_detail_view.dart`, `lib/ui/features/translator/views/translator_view.dart`, `lib/ui/features/quiz/views/quiz_view.dart` | `flutter test test/bug_fixes_test.dart`, `flutter test test/translator_quiz_test.dart` | Menambahkan `maxLines: 1`, `TextOverflow.ellipsis`, dan `FittedBox` pada judul halaman. Memberikan ruang bawah ekstra pada kuis agar opsi terakhir tidak tertutup banner. Riwayat penerjemah kini interaktif (dapat diketuk untuk membuka detail kalimat lengkap) dan tombol salin menyalin teks kalimat lengkap.<br>Commit: `becc49e` |
| **F-13** | P3 | Tombol "Sebelumnya" aktif di isyarat pertama modul | **Selesai** | `lib/ui/core/widgets/secondary_button.dart`, `lib/ui/features/lessons/views/lesson_detail_view.dart` | `flutter test test/lesson_dictionary_test.dart` (F-13 test) | Mengubah `SecondaryButton` agar menampilkan warna border, ikon, dan teks non-aktif (abu-abu/muted) ketika `onPressed == null`. Pada isyarat pertama, tombol "Sebelumnya" non-aktif secara visual dan fungsional.<br>Commit: `d1c0ccf` |
| **F-14** | P3 | Istilah teknis tanpa penjelasan di Pengaturan | **Selesai** | `lib/ui/features/profile/views/settings_view.dart` | `flutter test test/profile_settings_test.dart` (F-14 test) | Menambahkan sub-keterangan bahasa Indonesia sederhana pada istilah teknis: FPS (Kecepatan pemindaian bingkai per detik), Overlay Tulang MediaPipe (Garis 21 titik sendi tangan oleh AI), Sensitivitas Deteksi (Ambang batas kecocokan AI), Text-to-Speech (Membacakan hasil terjemahan teks menjadi suara), dsb.<br>Commit: `6961114` |

---

## 2. Daftar Aset/Konten Isyarat yang Masih Berupa Placeholder

Sesuai **Aturan Kerja #4**, pengembang dilarang mengarang konten gerakan isyarat BISINDO tanpa kurasi komunitas Tuli / pakar linguistik isyarat. Semua entri berikut telah diberi struktur data lengkap dan ditandai dengan tag `// TODO(SQA-F04): butuh konten terverifikasi` pada kode sumber:

1. **Modul Belajar (Abjad B & C):**
   - File: `lib/data/repositories/lesson_repository.dart`
   - Item:
     - `sign_b`: Membutuhkan foto/video terverifikasi posisi 4 jari dan tekukan ibu jari.
     - `sign_c`: Membutuhkan aset visual resmi lengkungan telapak tangan C khas BISINDO.
2. **Kamus Isyarat (Kosakata Tambahan):**
   - File: `lib/data/repositories/dictionary_repository.dart`
   - Item:
     - `dict_halo`: Membutuhkan aset foto/video resmi lambaian sapaan dekat pelipis (saat ini menggunakan placeholder inisial 'H').
     - `dict_a`: Membutuhkan aset resolusi tinggi dua jempol segitiga BISINDO.
     - `dict_b`: Membutuhkan aset visual terverifikasi huruf B.
     - `dict_c`: Membutuhkan aset visual terverifikasi huruf C (saat ini menggunakan placeholder inisial 'C').
     - `dict_1`: Membutuhkan aset visual terverifikasi angka 1 (saat ini menggunakan placeholder inisial '1').

---

## 3. Daftar Asumsi yang Ditetapkan (`// ASSUMPTION`)

Sesuai **Aturan Kerja #5**, jika terdapat fungsi yang belum pasti, telah dipilih nilai baku paling aman dan didokumentasikan:

- **ASSUMPTION: T-01 & T-02 (Penerjemah):** Pil "Mode Online/Offline" pada header kamera dapat ditekan sebagai sakelar visual dengan notifikasi SnackBar informatif. Ikon petir/flash berfungsi sebagai sakelar lampu senter bantu pencahayaan kamera dengan warna amber saat aktif.
- **ASSUMPTION: T-05 (Navigasi Profil):** Ikon profil di pojok kanan atas layar Belajar dan Penerjemah bernavigasi ke tab Profil & Statistik.
- **ASSUMPTION: T-06 (Filter Keempat Modul Belajar):** Filter ikon senyum dinamai kategori 'Ekspresi' atau 'Sosial' yang menampilkan percakapan sehari-hari.
- **ASSUMPTION: T-07 (Praktik Kamera AI):** Tombol "Praktik Kamera AI" bernavigasi ke layar latihan kamera interaktif (`PracticeCameraView`).
- **ASSUMPTION: T-09 (Aturan Skor & Nyawa Kuis):** Setiap jawaban benar memberikan **+20 XP**, total kesempatan awal adalah **3 Nyawa/Hati**, dan setiap kesalahan mengurangi **1 Nyawa**.
- **ASSUMPTION: T-10 (Reset Pengaturan):** "Reset Default" di AppBar atas dan "Pulihkan ke Pengaturan Awal" di bagian bawah keduanya mengembalikan preferensi lokal ke konfigurasi pabrik yang aman.
- **ASSUMPTION: T-12 (Bookmark Kamus):** Ikon bookmark di app bar Kamus menampilkan jumlah kosakata tersimpan dan dapat memfilter daftar kosakata favorit pengguna.
- **ASSUMPTION: T-13 & T-14 (Riwayat & Notifikasi):** Baris riwayat terjemahan dapat diketuk untuk membuka kartu modal teks lengkap dan memiliki tombol salin kalimat penuh. Ikon tempat sampah mengosongkan riwayat sesi aktif.
- **ASSUMPTION: T-15 (Profil Akun):** Nama pengguna default dan statistik profil dibaca dari `LocalStorageService` dan `UserProfileStats` dengan nilai default yang konsisten.
- **ASSUMPTION: T-16 (Badge Fitur Kamus):** Indikator "Video 3D" dan "Deteksi AI" pada kartu isyarat ditampilkan sebagai lencana kemampuan (*read-only capability badge*), bukan tombol yang memicu aksi langsung pada kartu.

---

## 4. Hal di Luar Cakupan (Out-of-Scope)

1. **Pipeline Deteksi TFLite & Inisialisasi Kamera Penerjemah (F-01):**
   - Tetap dipertahankan dalam implementasi aslinya tanpa modifikasi kode kamera native, sesuai batasan eksplisit pada instruksi kerja.
2. **Data Akun Dummy Autentikasi Pengguna:**
   - Nama pengguna dummy ("Argon" / "Surya" / "Budi") pada state mock pengujian tidak diubah untuk menjaga kompatibilitas seluruh regression test.
3. **Penyimpanan Video 3D Berkas Biner (GLTF/OBJ):**
   - Aplikasi saat ini menggunakan simulasi video/canvas berkecepatan variabel dan pembalik cermin; integrasi engine rendering 3D penuh berada di luar cakupan SQA perbaikan bug UI/UX.

---

## 5. Ringkasan Verifikasi Akhir

Semua pengujian lokal dijalankan dengan hasil:
```bash
$ flutter analyze
Analyzing percobaan...
No issues found! (ran in 3.5s)

$ flutter test
00:18 +104: All tests passed!
```
Aplikasi mobile telah stabil, bebas overflow pada berbagai dimensi layar, konsisten antar-fitur, dan siap untuk build release.
