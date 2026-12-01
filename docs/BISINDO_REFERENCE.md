# Referensi BISINDO untuk KONEKSIBI

Dokumen ini adalah catatan referensi untuk aplikasi KONEKSIBI di repo ini.
Bahasa di sini dibuat sederhana.

Disusun 1 Desember 2026, dari pencarian web pada hari itu.
Jangan pakai dokumen ini sebagai patokan akhir sebelum dicek ke pengajar Tuli.

## Peringatan penting, baca dulu

Banyak panduan di internet mencampur BISINDO dengan ASL (bahasa isyarat Amerika)
dan SIBI (Sistem Isyarat Bahasa Indonesia) yang memakai satu tangan.
Karena itu, deskripsi huruf di bawah ini, terutama yang dari panduan web,
**harus dicek ulang ke pengajar Tuli / GERKATIN sebelum dipakai sebagai patokan akhir.**

Jangan klaim deskripsi di sini sudah pasti benar untuk BISINDO dua tangan.
Kalau ada beda antara panduan web, seed di database, dan pengajar Tuli,
yang dipakai adalah pengajar Tuli.

## 1. BISINDO vs SIBI, singkat saja

- **BISINDO** adalah bahasa alami komunitas Tuli Indonesia.
  BISINDO diresmikan pada Kongres Nasional ke-6 GERKATIN di Bali tahun 2002.
- **SIBI** adalah sistem buatan pemerintah, bukan bahasa alami komunitas Tuli.
  SIBI memakai satu tangan dan mengikuti tata bahasa Indonesia lisan.

Jadi BISINDO dan SIBI itu beda. Jangan samakan.

Sumber:
https://abdiinsani.unram.ac.id/index.php/jurnal/article/download/1755/1074/16630

## 2. Huruf A-Z

Pembagian satu tangan dan dua tangan di bawah ini menurut
Rohmah Ageng Mursita 2015, seperti dikutip di jurnal di atas
dan di paper Recognition of Bisindo Alphabets.

- Satu tangan: C, E, I, J, L, O, R, U, V, Z
- Dua tangan: A, B, D, F, G, H, K, M, N, P, Q, S, T, W, X, Y

Deskripsi singkat di tabel ini sebagian besar dari panduan web satu tangan:
https://doc.deif.com/blog/learn-indonesian-sign-language-alphabet-a-complete-guide-1764810556

Untuk huruf dua tangan, deskripsi satu tangan itu **bukan patokan BISINDO dua tangan**.
Di tabel, deskripsi itu tetap ditulis supaya bisa dibandingkan,
tapi statusnya selalu "perlu validasi".

Untuk huruf A, B, C, dan angka 1, ada juga deskripsi dari seed
di `supabase_schema.sql` di repo ini. Kalau seed dan panduan web beda,
tulisannya tetap dicatat di tabel, dan statusnya "perlu validasi".

| Huruf | Tangan | Deskripsi singkat | Status |
|---|---|---|---|
| A | Dua | Panduan web satu tangan: kepalkan tangan, jempol ke atas. Seed BISINDO di repo: kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga. | Sudah sesuai seed di supabase_schema.sql, perlu validasi |
| B | Dua | Panduan web satu tangan: tangan datar, jari rapat ke atas, jempol masuk. Seed di repo: buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan. | Sudah sesuai seed di supabase_schema.sql, perlu validasi |
| C | Satu | Bentuk tangan seperti huruf C. Seed di repo: lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan. | Sudah sesuai seed di supabase_schema.sql, perlu validasi |
| D | Dua | Panduan web satu tangan: telunjuk ke atas, jari lain mengepal, jempol masuk. Bukan patokan dua tangan. | Perlu validasi |
| E | Satu | Jari melengkung ke dalam, ujung jari menyentuh jempol, seperti kepalan longgar. | Perlu validasi |
| F | Dua | Panduan web satu tangan: jempol dan telunjuk membentuk lingkaran, jari lain ke atas. Bukan patokan dua tangan. | Perlu validasi |
| G | Dua | Panduan web satu tangan: telunjuk lurus ke depan, jempol ke samping, bentuk L. Bukan patokan dua tangan. | Perlu validasi |
| H | Dua | Panduan web satu tangan: telunjuk dan jari tengah ke depan, rapat, jempol masuk. Bukan patokan dua tangan. | Perlu validasi |
| I | Satu | Kelingking ke atas, jari lain mengepal, jempol masuk. | Perlu validasi |
| J | Satu | Seperti I, tapi kelingking bergerak membentuk huruf J. | Perlu validasi |
| K | Dua | Panduan web satu tangan: kepal, telunjuk dan jari tengah ke atas bentuk V. Bukan patokan dua tangan. | Perlu validasi |
| L | Satu | Telunjuk ke atas, jempol ke samping, bentuk L. | Perlu validasi |
| M | Dua | Panduan web satu tangan: tiga jari (telunjuk, tengah, manis) ke atas, jempol masuk. Bukan patokan dua tangan. | Perlu validasi |
| N | Dua | Panduan web satu tangan: dua jari (telunjuk, tengah) ke atas, jempol masuk. Bukan patokan dua tangan. | Perlu validasi |
| O | Satu | Tangan membentuk huruf O. | Perlu validasi |
| P | Dua | Panduan web satu tangan: seperti K, tapi tangan mengarah ke bawah. Bukan patokan dua tangan. | Perlu validasi |
| Q | Dua | Panduan web satu tangan: seperti G, tapi tangan mengarah ke bawah. Bukan patokan dua tangan. | Perlu validasi |
| R | Satu | Telunjuk dan jari tengah disilangkan. | Perlu validasi |
| S | Dua | Panduan web satu tangan: kepal, jempol di depan jari. Bukan patokan dua tangan. | Perlu validasi |
| T | Dua | Panduan web satu tangan: jempol diselipkan di antara telunjuk dan jari tengah. Bukan patokan dua tangan. | Perlu validasi |
| U | Satu | Telunjuk dan jari tengah ke atas, rapat. | Perlu validasi |
| V | Satu | Telunjuk dan jari tengah ke atas, membuka bentuk V. | Perlu validasi |
| W | Dua | Panduan web satu tangan: telunjuk, tengah, manis ke atas, terpisah. Bukan patokan dua tangan. | Perlu validasi |
| X | Dua | Panduan web satu tangan: telunjuk melengkung seperti kait. Bukan patokan dua tangan. | Perlu validasi |
| Y | Dua | Panduan web satu tangan: jempol dan kelingking ke luar. Bukan patokan dua tangan. | Perlu validasi |
| Z | Satu | Telunjuk menggambar huruf Z di udara. | Perlu validasi |

Catatan: huruf A, B, dan C di atas sudah ada di seed `supabase_schema.sql`,
tapi tetap perlu validasi akhir karena panduan web dan seed tidak selalu sama.

## 3. Angka 1-10

Sumber: @ber.isyarat.

| Angka | Gerakan |
|---|---|
| 1 | Telunjuk ke atas |
| 2 | Dua jari |
| 3 | Tiga jari |
| 4 | Empat jari |
| 5 | Telapak terbuka |
| 6 | Jempol + lima jari |
| 7 | Dua jari satu tangan + lima jari tangan lain |
| 8 | Tiga jari + lima jari |
| 9 | Empat jari + lima jari |
| 10 | Dua tangan, sepuluh jari |

Status: perlu validasi ke pengajar Tuli sebelum dipakai sebagai patokan akhir.
Angka 1 sudah sesuai seed di `supabase_schema.sql`:
"Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal."
Itu pun tetap perlu validasi.

## 4. Sapaan

| Isyarat | Gerakan | Status |
|---|---|---|
| HALO | Angkat tangan ke bahu, buka telapak, lambaikan lembut. Seed di repo mirip, tapi posisinya di dekat pelipis: buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan. | Sudah sesuai seed di supabase_schema.sql, perlu validasi — posisi bahu dan pelipis beda, harus dicek |
| TERIMA KASIH | Tangan kanan terbuka rata, sentuh dagu, gerakkan melengkung ke depan ke arah lawan bicara, disertai senyum. Seed di repo: sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah. | Sudah sesuai seed di supabase_schema.sql, perlu validasi — seed bilang mendatar, sumber lain bilang melengkung |
| MAAF | Genggam tangan, letakkan di dada, putar perlahan. | Belum terverifikasi, jangan pakai dulu |
| TOLONG | Belum ada deskripsi yang terverifikasi. | Belum terverifikasi, jangan pakai dulu |
| SAMA-SAMA | Belum ada deskripsi yang terverifikasi. | Belum terverifikasi, jangan pakai dulu |

Sumber HALO:
https://www.popbela.com/career/working-life/ini-10-bahasa-isyarat-dasar-indonesia-agar-komunikasi-semakin-efektif-00-f1fqh-75xhx0?page=all

Sumber TERIMA KASIH:
https://pendidikan-matematika.fmipa.unesa.ac.id/post/cara-mengucapkan-terima-kasih-dalam-bahasa-isyarat-merayakan-kebetulan-indah-hari-tuli-nasional-international-thank-you-day-11-januari

Untuk MAAF, TOLONG, dan SAMA-SAMA, jangan pakai dulu sampai ada sumber kuat
dan sudah dicek ke pengajar Tuli. Jangan menebak gerakannya.

## 5. Dataset publik untuk latihan model

Jangan unduh 13 ribu gambar ke repo ini. Cukup pakai link di bawah,
unduh di komputer sendiri kalau mau latihan model, dan taruh hasil modelnya
saja di `assets/model/`.

### 1. rhiosutoyo — Indonesian-Sign-Language-BISINDO-Hand-Sign-Detection-Dataset

- Repo GitHub: rhiosutoyo/Indonesian-Sign-Language-BISINDO-Hand-Sign-Detection-Dataset
- Lisensi: MIT (file LICENSE di repo itu)
- Isi (dicek 1 Desember 2026 lewat GitHub API): 520 gambar A-Z,
  20 gambar per huruf, satu dan dua tangan. Foto diambil dengan
  kamera HP Redmi Note 10 Pro, diproses dengan Python OpenCV.
- Branch repo dataset: master (bukan main).
- Struktur folder: collectedimages/A sampai collectedimages/Z
  (nama folder huruf BESAR). Nama file: "A.<uuid>.jpg", contoh
  collectedimages/A/A.275ba73c-e263-11ed-b74a-001a7dda7115.jpg.
  Semua file gambar berformat JPG, bukan PNG.
- Ada juga folder train/ (416 JPG + 416 XML) dan test/ (104 JPG +
  104 XML), pembagian 4:1. Total semua file JPG di repo: 1.040.
  Total ukuran file: sekitar 37,4 MB.
- Paper dataset: DOI 10.1109/ICRAIE59459.2023.10468194.
- Disebut di:
  https://github.com/devnolife/amertasign-llm/commit/5d643ca110cd8a099effb212f9e8d92cfa667e3f

Dataset ini HANYA huruf A-Z. Tidak ada angka dan tidak ada kata
sapaan, jadi 1.png, halo.png, dan terima_kasih.png tidak bisa
diambil dari dataset ini. Itu harus foto asli sendiri.

Cara pakai: buka repo itu di GitHub, unduh di komputer sendiri,
pakai untuk latihan model, jangan masukkan semua gambar ke repo KONEKSIBI.
Untuk huruf A-Z, sudah ada script di repo ini:
server/scripts/download_bisindo_dataset.py — jalankan di komputer
sendiri, misal: python download_bisindo_dataset.py A B C.
Script itu menyimpan dengan nama a.png, b.png, dan seterusnya sesuai
supabase_schema.sql, tapi isi file-nya tetap JPEG dari dataset.

### 2. BISINDO Detection Dataset Jawa Barat — Kaggle

- Link: https://www.kaggle.com/datasets/ihsanfadil/deteksi-bisindo-jabar
- Isi: 13.927 citra, 30 kelas angka dan kata

Cara pakai: unduh dari Kaggle di komputer sendiri.
Jangan masukkan 13.927 gambar itu ke repo ini, repo akan jadi terlalu besar.

### 3. BISINDO Alphabets — Kaggle, oleh Achmad Noer

- Isi: 312 gambar, 26 kelas, 12 gambar per huruf
- Disebut di jurnal JAIC 2025 dan Mandiri IT 2025

Cara pakai: cari dataset "BISINDO Alphabets" oleh Achmad Noer di Kaggle,
unduh di komputer sendiri untuk latihan model huruf saja.

## 6. Yang masih kurang di aplikasi

Ini yang masih harus dilengkapi sebelum aplikasi bisa dibilang benar:

1. **Foto dan video asli untuk tiap isyarat**, di `assets/images/signs/`.
   Yang dibutuhkan sekarang, sesuai seed di `supabase_schema.sql`:
   `a.png`, `b.png`, `c.png`, `1.png`, `halo.png`, `terima_kasih.png`.
   Foto dan video harus dari orang asli yang memakai BISINDO,
   direkam dengan izin, dan sudah dicek gerakannya.
2. **File model AI** di `assets/model/`.
   Saat ini folder itu masih kosong. Model harus dilatih dari dataset di atas
   atau dari data asli yang direkam sendiri, bukan dari gambar hasil generate.
3. **Validasi akhir oleh pengajar Tuli / GERKATIN.**
   Semua huruf, angka, dan sapaan di atas harus dicek satu per satu
   oleh pengajar Tuli sebelum dipakai di aplikasi untuk belajar.

**Jangan pakai gambar hasil generate AI sebagai foto asli.**
Gambar generate AI bukan foto gerakan asli, bisa salah bentuk tangan,
dan bisa menyesatkan orang yang belajar. Kalau belum ada foto asli,
tulis saja "foto belum ada", jangan ganti dengan gambar generate AI.

## Sumber

- BISINDO vs SIBI, Kongres Nasional ke-6 GERKATIN di Bali 2002:
  https://abdiinsani.unram.ac.id/index.php/jurnal/article/download/1755/1074/16630
- Deskripsi huruf A-Z satu tangan:
  https://doc.deif.com/blog/learn-indonesian-sign-language-alphabet-a-complete-guide-1764810556
- HALO:
  https://www.popbela.com/career/working-life/ini-10-bahasa-isyarat-dasar-indonesia-agar-komunikasi-semakin-efektif-00-f1fqh-75xhx0?page=all
- TERIMA KASIH:
  https://pendidikan-matematika.fmipa.unesa.ac.id/post/cara-mengucapkan-terima-kasih-dalam-bahasa-isyarat-merayakan-kebetulan-indah-hari-tuli-nasional-international-thank-you-day-11-januari
- Dataset rhiosutoyo, disebut di:
  https://github.com/devnolife/amertasign-llm/commit/5d643ca110cd8a099effb212f9e8d92cfa667e3f
- Dataset BISINDO Jawa Barat, Kaggle:
  https://www.kaggle.com/datasets/ihsanfadil/deteksi-bisindo-jabar
- Angka 1-10: @ber.isyarat
- Pembagian satu/dua tangan: Rohmah Ageng Mursita 2015, dikutip di jurnal di atas
  dan di paper Recognition of Bisindo Alphabets
- Seed A, B, C, 1, HALO, TERIMA KASIH: `supabase_schema.sql` di repo ini
