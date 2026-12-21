# Model Angka 0–9 BISINDO KONEKSIBI v2 — Laporan Jujur (21 Des 2026)

**Belum dipasang ke aplikasi. Belum beres: angka 1 masih hampir selalu
ditolak di sesi baru.** Angka 3 membaik besar, 2/4/5 bagus, huruf tidak
ada yang lolos jadi angka. Rekomendasi: jangan dipasang sebagai
pengganti aturan dulu; yang paling membantu berikutnya rekaman Azis
sendiri 0–9, terutama 1, 0, dan 6–9 dua tangan.

## Akar masalah v1 yang ketemu

1. Angka 1 di data latih v1 hanya dari media Kamus (1 penutur,
   12 bingkai). Sesi Jabar 20250619 tidak punya angka 1, dan sesi
   20250714 (1 = 100 citra) waktu itu ditahan sebagai validasi,
   tidak ikut melatih.
2. Bentuk 1 dan 3 berubah antar sesi penutur yang sama: di sesi uji
   20251025 jempol 1 mengarah keluar menyamping (mirip L) dan
   telunjuknya memendek ke kamera; telunjuk 3 juga memendek.
   Titik 2D-nya jadi beda jauh dari sesi latih.
3. Augmentasi v1 (putar ±30°, cermin, noise) tidak meniru kemiringan
   tangan ke kamera.

## Perbaikan v2

- Sesi 20250714 ikut melatih (ambang v1 sudah dipilih sebelumnya;
  sesi uji 20251025 tetap ditahan utuh, tidak dipakai melatih).
- Augmentasi kaya: putar ±40°, skala anisotropik arah acak + geser
  (tilt kamera), pendekkan satu rantai jari ke pangkalnya
  (jari menunjuk kamera, telunjuk lebih sering), putar rantai jempol
  ±35°, cermin, noise. Negatif keras huruf mirip E V U L I C O F W
  ditambah.
- Ambang per kelas: 1 dan 3 ambang 0,35 margin 0,05; kelas lain
  0,5 / 0,10. Angka tampil bila diterima 2 prediksi berurutan.
- Ensemble 3 MLP (128, 64) sama seperti v1, fitur 2D sama persis,
  jadi inferensi browser tinggal ganti ambang per kelas.

## Hasil uji sesi baru yang sama (20251025, 759 citra, angka 1–5)

| | v1 | v2 |
|---|---|---|
| Benar & diterima | 58,9% | **71,7%** |
| Tepat saat tampil | 99,8% | 98,2% |
| 1 | 3/141 | 15/141 |
| 2 | 134/153 | 138/153 |
| 3 | 0/155 | **81/155** |
| 4 | 154/154 | 154/154 |
| 5 | 156/156 | 156/156 |

Kegagalan tetap hampir semua ditolak BUKAN_ISYARAT (1→BUKAN 110,
3→BUKAN 73), bukan tertukar. Salah lolos: huruf E, V, U, L, I, C, O,
F, W masing-masing **0%**; kata Jabar 0,35%; digit diputar 60–120°
0,25%; tanpa tangan 0%. Jadi 3/E dan 2/V tidak tertukar ke arah
huruf jadi angka. Angka 0 dan 6–9 tetap hanya 1 penutur Kamus
(6–9 dua tangan sesuai Kamus; varian satu tangan Jabar dijawab
BUKAN_ISYARAT, kecuali sebagian 9 terbaca 1 — disengaja, bentuknya
beda dari yang diajarkan Kamus).

## Percobaan lain yang dicoba dan dibuang

- Fitur ekstensi jari tambahan: 70,0% (1 = 18/141, 3 = 67/155).
- Tukar rantai telunjuk↔tengah + bobot 1/3: 63,8%.
- World landmarks 3D MediaPipe (ekstrak ulang xyz): 69,4%,
  1 malah 1/141.
- Negatif diringankan: 64,2%. Ensemble 7 + jaringan lebih besar:
  66,0%. Augmentasi khusus putaran kelas 1: rerun konfigurasi sama
  65,2–67,5%.
- Varians antar konfigurasi/seed besar (64–72%), jadi angka v2
  71,7% adalah hasil terbaik terukur di sesi ini, bukan jaminan
  di tangan baru. Sesi uji yang sama dipakai berulang untuk memilih
  konfigurasi — risiko menyesuaikan diri ke penutur sesi itu ada.
  Bukti akhir tetap tes tangan Azis.

## Berkas

- `model_angka_v2.json` (96 KB, ensemble 3 jaringan int8,
  ambang per kelas di dalamnya)
- `inferensi_browser.js` — teruji Node: contoh Kamus 1, 3, 5, 8
  benar skor ≥0,997, tanpa tangan BUKAN_ISYARAT, ±0,15 ms/prediksi.
- `metrik_v2.json`, `latih_v2.py`, `eksperimen.py`,
  `eksperimen_world.py`, `ekstrak_xyz.py`, log eksperimen B–J.
- Data sama seperti v1: Jabar CC BY-SA 4.0 (GERKATIN Bogor) +
  Kamus Mendeley CC BY 4.0. Semua bentuk tetap perlu validasi
  guru Tuli/GERKATIN.

## Kesimpulan

3 sudah setengah beres (0 → 81/155), 1 belum (15/141): bentuk 1
sesi baru bertabrakan dengan huruf L dan tidak ada contoh bentuk itu
di data latih berlisensi yang ketemu. Melatih lebih keras dari data
yang sama tidak menutupnya. Rekaman Azis 0–9 beberapa kali di
kameranya, terutama 1 dengan jempol menyamping, 0, dan 6–9 dua
tangan, adalah jalan yang paling masuk akal berikutnya.
