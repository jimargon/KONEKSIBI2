#!/usr/bin/env python3
"""Unduh gambar isyarat BISINDO (huruf A-Z) dari dataset publik rhiosutoyo.

Dataset:
  rhiosutoyo/Indonesian-Sign-Language-BISINDO-Hand-Sign-Detection-Dataset
  Lisensi: MIT (file LICENSE di repo dataset).
  Isi (dicek 1 Desember 2026 lewat GitHub API):
  - 520 foto, 20 foto per huruf A-Z.
  - Folder: collectedimages/A sampai collectedimages/Z (huruf BESAR).
  - Nama file di dataset: "A.<uuid>.jpg", contoh:
    collectedimages/A/A.275ba73c-e263-11ed-b74a-001a7dda7115.jpg
  - Branch dataset: master (bukan main).
  - Ada juga folder train/ dan test/ (pembagian 4:1) berisi file XML
    labelImg. Script ini tidak memakai folder itu.
  - Dataset ini TIDAK punya angka (1.png) dan TIDAK punya kata sapaan
    (halo.png, terima_kasih.png). Yang seperti itu harus foto asli sendiri.

PENTING, baca dulu:
  1. Gambar dataset ini BUKAN foto gerakan asli yang direkam untuk
     aplikasi KONEKSIBI. Foto asli tetap harus direkam sendiri dengan
     izin, dan gerakannya dicek pengajar Tuli / GERKATIN.
     Gambar dataset hanya contoh sementara, bukan patokan akhir.
  2. Lisensi dataset adalah MIT. Kalau gambar dipakai, cantumkan sumbernya.
  3. CATATAN FORMAT: semua file gambar di dataset berformat JPEG (.jpg),
     sedangkan supabase_schema.sql memakai nama .png (a.png, b.png, ...).
     Script ini menyimpan dengan nama .png sesuai schema, supaya langsung
     cocok dengan gambar_url di database, TAPI isi file-nya tetap JPEG.
     Flutter tetap bisa menampilkan karena membaca isi file, bukan nama
     belakangnya. Kalau mau file PNG asli, ubah dulu file JPG hasil
     unduhan ke PNG dengan aplikasi gambar, atau ubah gambar_url di
     supabase_schema.sql menjadi .jpg.

Cara pakai (jalankan dari komputer sendiri, bukan di repo):
  python download_bisindo_dataset.py A B C
  python download_bisindo_dataset.py semua     (satu gambar per huruf A-Z)
  python download_bisindo_dataset.py A --out /tmp/contoh

  - Script hanya mengunduh SATU gambar per huruf yang diminta, yaitu
    gambar pertama di folder huruf itu. Bukan 20 foto sekaligus.
    Jangan unduh semua 520 foto ke repo.
  - File yang sudah ada dilewati, tidak diunduh ulang.
  - Huruf, angka, atau kata yang tidak ada di dataset (misal: 1, halo,
    terima_kasih) dilewati dan ditulis "tidak ada di dataset".

Hanya memakai pustaka bawaan Python: urllib.request, json, pathlib.
"""

import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

# Repo dataset (publik, tidak butuh login).
REPO_OWNER = "rhiosutoyo"
REPO_NAME = "Indonesian-Sign-Language-BISINDO-Hand-Sign-Detection-Dataset"
BRANCH = "master"  # Branch dataset ini "master", bukan "main".

API_BASE = (
    f"https://api.github.com/repos/{REPO_OWNER}/{REPO_NAME}/contents"
)
RAW_BASE = (
    f"https://raw.githubusercontent.com/{REPO_OWNER}/{REPO_NAME}"
    f"/{BRANCH}/collectedimages"
)

# Byte awal file gambar yang benar.
# JPEG: FF D8 FF | PNG: 89 50 4E 47
JPEG_AWAL = bytes.fromhex("FFD8FF")
PNG_AWAL = bytes.fromhex("89504E47")

# Nama file yang dipakai aplikasi, sesuai supabase_schema.sql.
# Huruf A-Z -> huruf kecil + .png. Angka dan kata sapaan tidak ada
# di dataset ini, jadi script akan menulis "tidak ada di dataset".
NAMA_FILE = {huruf: f"{huruf.lower()}.png" for huruf in "ABCDEFGHIJKLMNOPQRSTUVWXYZ"}


def _buka_url(url):
    """Buka satu URL, pakai User-Agent supaya GitHub tidak menolak."""
    permintaan = urllib.request.Request(
        url, headers={"User-Agent": "KONEKSIBI-download-script"}
    )
    return urllib.request.urlopen(permintaan, timeout=30)


def daftar_file_huruf(huruf):
    """Minta daftar file di folder satu huruf lewat GitHub API.

    Nama file di dataset tidak bisa ditebak (pakai UUID), jadi harus
    tanya dulu ke API. Mengembalikan daftar nama file .jpg, urut abjad.
    """
    url = f"{API_BASE}/collectedimages/{huruf}"
    try:
        with _buka_url(url) as jawaban:
            isi = json.loads(jawaban.read().decode("utf-8"))
    except urllib.error.HTTPError as galat:
        if galat.code == 404:
            return []
        if galat.code == 403:
            print("  GAGAL: GitHub menolak (batas akses API tercapai). Coba lagi nanti.")
            return []
        print(f"  GAGAL: GitHub menjawab HTTP {galat.code}.")
        return []
    except urllib.error.URLError as galat:
        print(f"  GAGAL: tidak bisa tersambung ke GitHub ({galat.reason}).")
        return []
    nama = [
        item["name"]
        for item in isi
        if item.get("type") == "file"
        and item.get("name", "").lower().endswith(".jpg")
    ]
    return sorted(nama)


def unduh_satu_huruf(huruf, folder_tujuan):
    """Unduh satu gambar untuk satu huruf. Kembalikan status singkat.

    Status: "berhasil", "sudah ada", "tidak ada di dataset", "gagal".
    """
    nama_target = NAMA_FILE[huruf]
    tujuan = folder_tujuan / nama_target

    if tujuan.exists():
        print(f"  {huruf} -> {nama_target}: dilewati, file sudah ada.")
        return "sudah ada"

    daftar = daftar_file_huruf(huruf)
    if not daftar:
        print(f"  {huruf}: tidak ada di dataset.")
        return "tidak ada di dataset"

    # Ambil gambar pertama saja, supaya tidak mengunduh 20 foto sekaligus.
    nama_sumber = daftar[0]
    url = f"{RAW_BASE}/{huruf}/{nama_sumber}"
    print(f"  {huruf} -> {nama_target} (dari {nama_sumber}) ... ", end="")

    try:
        with _buka_url(url) as jawaban:
            data = jawaban.read()
    except (urllib.error.HTTPError, urllib.error.URLError) as galat:
        print(f"GAGAL ({galat}).")
        return "gagal"

    # Cek byte awal dulu, sebelum simpan. Bukan gambar -> jangan simpan.
    if data[:3] == JPEG_AWAL:
        jenis = "JPEG"
    elif data[:4] == PNG_AWAL:
        jenis = "PNG"
    else:
        print("GAGAL (isi file bukan gambar PNG/JPEG).")
        return "gagal"

    tujuan.parent.mkdir(parents=True, exist_ok=True)
    tujuan.write_bytes(data)
    print(f"OK ({jenis}, {len(data)} byte).")
    if jenis == "JPEG":
        print(
            "    Catatan: isi file ini JPEG, tapi namanya .png sesuai "
            "supabase_schema.sql. Lihat catatan format di atas file ini."
        )
    return "berhasil"


def main(argumen):
    """Jalankan script. Argumen: huruf yang mau diunduh, misal A B C."""
    folder_tujuan = None
    huruf_diminta = []

    for arg in argumen:
        if arg == "--out":
            continue
        huruf_diminta.append(arg)

    # Pilihan --out untuk ganti folder tujuan (untuk coba-coba saja).
    if "--out" in argumen:
        posisi = argumen.index("--out")
        if posisi + 1 < len(argumen):
            folder_tujuan = Path(argumen[posisi + 1])
            huruf_diminta = [
                a for a in huruf_diminta if a != argumen[posisi + 1]
            ]

    if not huruf_diminta:
        print("Cara pakai:")
        print("  python download_bisindo_dataset.py A B C")
        print("  python download_bisindo_dataset.py semua")
        print()
        print("Tidak ada huruf yang diminta, tidak ada yang diunduh.")
        print("Dataset ini hanya punya huruf A-Z.")
        print("Angka (1) dan kata sapaan (halo, terima_kasih) tidak ada")
        print("di dataset, harus foto asli sendiri.")
        return 1

    if folder_tujuan is None:
        # Script ini ada di server/scripts/, jadi akar repo = 2 tingkat ke atas.
        akar_repo = Path(__file__).resolve().parents[2]
        folder_tujuan = akar_repo / "assets" / "images" / "signs"

    # "semua" artinya satu gambar per huruf A-Z, bukan semua 520 foto.
    if len(huruf_diminta) == 1 and huruf_diminta[0].lower() == "semua":
        huruf_diminta = list("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    hitung = {"berhasil": 0, "sudah ada": 0, "tidak ada di dataset": 0, "gagal": 0}

    print(f"Folder tujuan: {folder_tujuan}")
    for arg in huruf_diminta:
        huruf = arg.strip().upper()
        if len(huruf) != 1 or huruf not in NAMA_FILE:
            print(f"  {arg}: tidak ada di dataset.")
            hitung["tidak ada di dataset"] += 1
            continue
        status = unduh_satu_huruf(huruf, folder_tujuan)
        hitung[status] += 1

    print()
    print("Ringkasan:")
    print(f"  Berhasil diunduh : {hitung['berhasil']}")
    print(f"  Sudah ada (dilewati): {hitung['sudah ada']}")
    print(f"  Tidak ada di dataset: {hitung['tidak ada di dataset']}")
    print(f"  Gagal            : {hitung['gagal']}")
    if hitung["tidak ada di dataset"]:
        print()
        print("Yang tidak ada di dataset ini (angka dan kata sapaan)")
        print("harus foto asli sendiri, bukan dari dataset ini.")
    return 0 if hitung["gagal"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
