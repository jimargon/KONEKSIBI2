"""Server KONEKSIBI — API untuk aplikasi Kamus Isyarat BISINDO.

Jalankan dari folder server/:
    pip install -r requirements.txt
    uvicorn main:app --host 0.0.0.0 --port 8000

Endpoint:
    GET  /              - cek server jalan
    GET  /health        - cek kesehatan server
    GET  /signs         - daftar semua isyarat dari data/signs.json
    GET  /signs/{label} - satu isyarat, 404 kalau tidak ada
    POST /detect        - deteksi isyarat dari foto (multipart, field "file")

Catatan penting soal /detect:
    Deteksi di sini HANYA aturan hitung jari sederhana untuk satu tangan,
    jadi hanya bisa mendeteksi angka 1-5. Huruf A-Z, sapaan (HALO,
    TERIMA KASIH), dan angka 6-10 TIDAK BISA dideteksi dengan aturan ini —
    huruf butuh model yang dilatih dari data foto, bukan hitung jari.
    Angka 6-10 butuh dua tangan, sedangkan aturan ini hanya untuk satu tangan.
"""

import json
import math
from pathlib import Path

from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

app = FastAPI(title="KONEKSIBI server")

# Izinkan aplikasi Flutter (HP / emulator / web) memanggil API ini.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# signs.json dibaca dari folder yang sama dengan file ini (server/data/).
SIGNS_PATH = Path(__file__).resolve().parent / "data" / "signs.json"

_signs_cache = None


def load_signs():
    """Baca signs.json sekali, lalu pakai hasil yang sama untuk request berikut."""
    global _signs_cache
    if _signs_cache is None:
        with open(SIGNS_PATH, encoding="utf-8") as f:
            _signs_cache = json.load(f)
    return _signs_cache


@app.get("/")
def root():
    return {
        "status": "ok",
        "app": "KONEKSIBI server",
        "message": "Server KONEKSIBI jalan. Lihat /signs untuk daftar isyarat, dan kirim foto ke /detect untuk deteksi.",
    }


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/signs")
def list_signs():
    """Kembalikan semua isyarat dari server/data/signs.json."""
    return load_signs()


@app.get("/signs/{label}")
def get_sign(label: str):
    """Kembalikan satu isyarat berdasarkan label (tidak peduli huruf besar/kecil)."""
    for entry in load_signs():
        if entry["label"].upper() == label.upper():
            return entry
    raise HTTPException(status_code=404, detail=f"Isyarat '{label}' tidak ditemukan.")


# --- Aturan hitung jari untuk /detect (satu tangan saja) ---------------------
# MediaPipe memberi 21 landmark per tangan. Nomor yang dipakai:
#   0  = pergelangan tangan
#   3  = sendi jempol, 4 = ujung jempol
#   6  = sendi telunjuk, 8 = ujung telunjuk
#   10 = sendi jari tengah, 12 = ujung jari tengah
#   14 = sendi jari manis, 16 = ujung jari manis
#   18 = sendi kelingking, 20 = ujung kelingking
#
# Jari tegak: ujung jari lebih tinggi dari sendinya (nilai y makin kecil
# ke atas, karena y = 0 ada di atas gambar).
# Jempol tegak: ujung jempol lebih jauh dari pergelangan dibanding sendinya.

def _jari_tegak(landmarks, ujung, sendi):
    return landmarks[ujung]["y"] < landmarks[sendi]["y"]


def _jempol_tegak(landmarks):
    def jarak(a, b):
        return math.hypot(
            landmarks[a]["x"] - landmarks[b]["x"],
            landmarks[a]["y"] - landmarks[b]["y"],
        )

    return jarak(4, 0) > jarak(3, 0)


def _klasifikasi_satu_tangan(landmarks):
    """Aturan sederhana: hanya angka 1-5 dari jumlah jari yang tegak.

    Jempol diabaikan untuk angka 1-4 (posisinya paling sulit diukur dengan
    aturan jarak), dan harus tegak untuk angka 5 (telapak terbuka).
    Pola lain -> "tidak dikenali".
    """
    telunjuk = _jari_tegak(landmarks, 8, 6)
    tengah = _jari_tegak(landmarks, 12, 10)
    manis = _jari_tegak(landmarks, 16, 14)
    kelingking = _jari_tegak(landmarks, 20, 18)
    jempol = _jempol_tegak(landmarks)

    empat_jari = (telunjuk, tengah, manis, kelingking)

    if empat_jari == (True, True, True, True) and jempol:
        return "5", 0.85
    if empat_jari == (True, True, True, True):
        return "4", 0.85
    if empat_jari == (True, True, True, False):
        return "3", 0.85
    if empat_jari == (True, True, False, False):
        return "2", 0.85
    if empat_jari == (True, False, False, False):
        return "1", 0.85
    return "tidak dikenali", 0.3


@app.post("/detect")
async def detect(file: UploadFile = File(...)):
    """Deteksi isyarat dari satu foto (JPEG/PNG, field multipart "file").

    MediaPipe di-import di dalam fungsi supaya endpoint lain (misalnya
    GET /signs) tetap jalan walau mediapipe / opencv belum terpasang.
    Kalau mediapipe tidak ada, endpoint ini menjawab 503.
    """
    try:
        import cv2
        import mediapipe as mp
        import numpy as np
    except ImportError:
        return JSONResponse(
            status_code=503,
            content={
                "detail": "MediaPipe / OpenCV belum terpasang di server. Jalankan: pip install -r requirements.txt"
            },
        )

    data = await file.read()
    gambar = cv2.imdecode(np.frombuffer(data, np.uint8), cv2.IMREAD_COLOR)
    if gambar is None:
        raise HTTPException(
            status_code=400,
            detail="File bukan gambar JPEG/PNG yang bisa dibaca.",
        )

    rgb = cv2.cvtColor(gambar, cv2.COLOR_BGR2RGB)
    mp_hands = mp.solutions.hands
    with mp_hands.Hands(
        static_image_mode=True,
        max_num_hands=2,
        min_detection_confidence=0.5,
    ) as hands:
        hasil = hands.process(rgb)

    daftar_tangan = []
    if hasil.multi_hand_landmarks:
        for landmark_tangan, info_tangan in zip(
            hasil.multi_hand_landmarks, hasil.multi_handedness
        ):
            titik = [
                {"x": round(p.x, 4), "y": round(p.y, 4), "z": round(p.z, 4)}
                for p in landmark_tangan.landmark
            ]
            daftar_tangan.append(
                {
                    "handedness": info_tangan.classification[0].label,
                    "landmarks": titik,
                }
            )

    jumlah_tangan = len(daftar_tangan)
    landmark_pertama = daftar_tangan[0]["landmarks"] if daftar_tangan else []

    if jumlah_tangan == 0:
        label, confidence = "tidak dikenali", 0.0
        pesan = "Tidak ada tangan yang terdeteksi di gambar."
    elif jumlah_tangan == 2:
        # Dua tangan terdeteksi, tapi aturan sederhana ini hanya untuk satu tangan.
        label, confidence = "tidak dikenali", 0.3
        pesan = "Aturan sederhana ini hanya untuk satu tangan, angka 6-10 butuh dua tangan."
    else:
        label, confidence = _klasifikasi_satu_tangan(landmark_pertama)
        if label == "tidak dikenali":
            pesan = (
                "Pola jari tidak dikenali. Aturan sederhana ini hanya bisa "
                "mendeteksi angka 1-5 dengan satu tangan; huruf A-Z butuh "
                "model yang dilatih, bukan hitung jari."
            )
        else:
            pesan = f"Terdeteksi angka {label}."

    return {
        "label": label,
        "confidence": confidence,
        "is_simulation": False,
        "hands_detected": jumlah_tangan,
        "landmarks": landmark_pertama,
        "hands": daftar_tangan,
        "message": pesan,
    }
