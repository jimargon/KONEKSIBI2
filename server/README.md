# Server KONEKSIBI

Server API untuk aplikasi Kamus Isyarat BISINDO (KONEKSIBI).
Dibuat dengan FastAPI + MediaPipe.

## Cara menjalankan

Jalankan perintah ini dari folder `server/`:

```bash
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
```

Lalu buka di browser: http://localhost:8000

Kalau mau lihat daftar endpoint yang bisa dicoba langsung,
buka http://localhost:8000/docs

## Endpoint

| Method | Alamat | Kegunaan |
|---|---|---|
| GET | `/` | Cek server jalan |
| GET | `/health` | Cek kesehatan server, menjawab `{"status": "ok"}` |
| GET | `/signs` | Daftar semua isyarat (huruf, angka, sapaan) dari `data/signs.json` |
| GET | `/signs/{label}` | Satu isyarat, contoh `/signs/A` atau `/signs/halo`. Menjawab 404 kalau label tidak ada |
| POST | `/detect` | Deteksi isyarat dari satu foto (JPEG/PNG). Kirim sebagai multipart, nama field-nya `file` |

Contoh jawaban `/detect` kalau ada satu tangan terdeteksi:

```json
{
  "label": "1",
  "confidence": 0.85,
  "is_simulation": false,
  "hands_detected": 1,
  "landmarks": [{"x": 0.5, "y": 0.4, "z": 0.0}],
  "hands": [{"handedness": "Right", "landmarks": []}],
  "message": "Terdeteksi angka 1."
}
```

`landmarks` berisi 21 titik tangan pertama (atau kosong kalau tidak ada
tangan). `hands` berisi daftar semua tangan yang terdeteksi, masing-masing
dengan `handedness` (`Right` / `Left`) dan 21 `landmarks` miliknya.

## Isyarat yang benar-benar bisa dideteksi

**Hanya angka 1 sampai 5, dengan satu tangan.**

Server memakai aturan hitung jari sederhana dari MediaPipe:
satu jari tegak = 1, dua jari = 2, tiga jari = 3, empat jari = 4,
lima jari tegak (telapak terbuka) = 5.

## Yang belum bisa dideteksi

- **Huruf A-Z** — bentuk huruf tidak bisa ditebak dari hitung jari.
  Butuh model yang dilatih dari foto-foto huruf BISINDO asli.
- **Sapaan (HALO, TERIMA KASIH, MAAF, TOLONG, SAMA-SAMA)** — ini gerakan,
  bukan bentuk tangan diam. Butuh model yang dilatih dari video/gerakan.
- **Angka 6-10** — butuh dua tangan, sedangkan aturan di server ini
  hanya untuk satu tangan.

Daftar lengkap isyarat beserta deskripsinya ada di `data/signs.json`.
Semua deskripsi di sana masih berstatus **"perlu validasi"** (atau
**"belum terverifikasi, jangan pakai dulu"** untuk MAAF, TOLONG, dan
SAMA-SAMA) — harus dicek ke pengajar Tuli / GERKATIN sebelum dipakai
sebagai patokan akhir. Lihat `docs/BISINDO_REFERENCE.md` di repo ini.

## Penting: server ini jalan di laptop sendiri

Server ini **bukan otomatis online di internet**.
Server jalan di laptop yang menjalankan perintah `uvicorn` di atas.

Supaya HP bisa mengakses server ini:

1. HP dan laptop harus tersambung ke **WiFi yang sama**.
2. Di aplikasi Flutter, alamat server diisi dengan **IP laptop**,
   contoh: `http://192.168.1.10:8000` (ganti dengan IP laptop masing-masing).
   Cara cek IP laptop: di Windows jalankan `ipconfig`, di Mac/Linux
   jalankan `ip addr` atau `ifconfig`, lalu cari alamat IPv4 WiFi.
3. **Jangan pakai `10.0.2.2`** di HP asli — alamat itu hanya berlaku
   untuk emulator Android di laptop yang sama, bukan untuk HP fisik.
4. Kalau laptop memakai firewall, izinkan port 8000.
