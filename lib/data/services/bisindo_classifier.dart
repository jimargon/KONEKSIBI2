// Aturan huruf A-Z dipindah apa adanya (ambang sama) dari Tutur Tangan
// tim Walker Alpha (src/utils/bisindoClassifier.ts dan
// motionGestureTracker.ts), keputusan Azis 19 Des 2026. MediaPipe hanya
// memberi 21 titik per tangan; huruf ditentukan hitungan geometri ini.
// Bentuk isyarat perlu validasi guru Tuli/GERKATIN.
import 'dart:math' as math;

class TitikTangan {
  final double x;
  final double y;
  const TitikTangan(this.x, this.y);
}


/// Koreksi aspek rasio (perbaikan 21 Des 2026): titik MediaPipe
/// ternormalisasi 0-1 terhadap lebar DAN tinggi video yang beda.
/// Di video 960x540, geseran x 0,1 = 96 piksel sedangkan y 0,1 =
/// 54 piksel, jadi jarak/sudut dari titik mentah terdistorsi
/// (lingkaran jadi elips, arah jari miring). Kalikan x dengan
/// lebar/tinggi supaya satuan x dan y sama (setara x*lebar,
/// y*tinggi lalu dibagi tinggi). Sesudah ini semua jarak relatif
/// palmSize dan sudut vektor di bawah benar secara geometri,
/// tahan jarak tangan dan kemiringan ringan. Titik mentah tetap
/// dipakai menggambar kerangka; yang dikoreksi hanya klasifikasi.
List<List<TitikTangan>> koreksiAspekRasio(
  List<List<TitikTangan>> tangan,
  double lebarVideo,
  double tinggiVideo,
) {
  if (lebarVideo <= 0 || tinggiVideo <= 0) return tangan;
  final rasio = lebarVideo / tinggiVideo;
  if ((rasio - 1).abs() < 0.01) return tangan;
  return tangan
      .map((h) => h.map((t) => TitikTangan(t.x * rasio, t.y)).toList())
      .toList();
}

double _hypot(double a, double b) => math.sqrt(a * a + b * b);
double _abs(double a) => a.abs();



class _Lm {
  static const int WRIST = 0;
  static const int THUMB_CMC = 1;
  static const int THUMB_MCP = 2;
  static const int THUMB_IP = 3;
  static const int THUMB_TIP = 4;
  static const int INDEX_MCP = 5;
  static const int INDEX_PIP = 6;
  static const int INDEX_DIP = 7;
  static const int INDEX_TIP = 8;
  static const int MIDDLE_MCP = 9;
  static const int MIDDLE_PIP = 10;
  static const int MIDDLE_DIP = 11;
  static const int MIDDLE_TIP = 12;
  static const int RING_MCP = 13;
  static const int RING_PIP = 14;
  static const int RING_DIP = 15;
  static const int RING_TIP = 16;
  static const int PINKY_MCP = 17;
  static const int PINKY_PIP = 18;
  static const int PINKY_DIP = 19;
  static const int PINKY_TIP = 20;
}


double _dist(TitikTangan a, TitikTangan b) {
  return _hypot(a.x - b.x, a.y - b.y);
}

/**
 * Kosinus sudut kelurusan jari pada sendi PIP:
 * ~1.0 = jari lurus penuh, ~0.0 = melengkung 90°, < 0 = terlipat rapat.
 */
double _fingerStraightness(
  List<TitikTangan> lm,
  int mcpIdx,
  int pipIdx,
  int tipIdx
) {
  final mcp = lm[mcpIdx];
  final pip = lm[pipIdx];
  final tip = lm[tipIdx];

  final v1x = pip.x - mcp.x;
  final v1y = pip.y - mcp.y;
  final v2x = tip.x - pip.x;
  final v2y = tip.y - pip.y;

  final mag1 = _hypot(v1x, v1y);
  final mag2 = _hypot(v2x, v2y);
  if (mag1 < 1e-5 || mag2 < 1e-5) return 0;

  return (v1x * v2x + v1y * v2y) / (mag1 * mag2);
}

/** Kelurusan sendi ujung jari (DIP -> TIP vs PIP -> DIP) untuk membedakan telunjuk lurus (L) vs melengkung (C) */
double _fingerTipStraightness(
  List<TitikTangan> lm,
  int pipIdx,
  int dipIdx,
  int tipIdx
) {
  final pip = lm[pipIdx];
  final dip = lm[dipIdx];
  final tip = lm[tipIdx];

  final v1x = dip.x - pip.x;
  final v1y = dip.y - pip.y;
  final v2x = tip.x - dip.x;
  final v2y = tip.y - dip.y;

  final mag1 = _hypot(v1x, v1y);
  final mag2 = _hypot(v2x, v2y);
  if (mag1 < 1e-5 || mag2 < 1e-5) return 0;

  return (v1x * v2x + v1y * v2y) / (mag1 * mag2);
}

/** Jari berdiri lurus (untuk I, L, U, V) */
bool _isFingerStraight(
  List<TitikTangan> lm,
  int mcpIdx,
  int pipIdx,
  int tipIdx,
  [double minCos = 0.68]
) {
  final wrist = lm[_Lm.WRIST];
  final tipDist = _dist(wrist, lm[tipIdx]);
  final pipDist = _dist(wrist, lm[pipIdx]);
  final mcpDist = _dist(wrist, lm[mcpIdx]);
  final cos = _fingerStraightness(lm, mcpIdx, pipIdx, tipIdx);

  return tipDist > pipDist * 1.06 && tipDist > mcpDist * 1.15 && cos > minCos;
}

/** Ibu jari terbuka menjauh dari telapak */
bool _isThumbOut(List<TitikTangan> lm, double palmSize) {
  final thumbTip = lm[_Lm.THUMB_TIP];
  final thumbIp = lm[_Lm.THUMB_IP];
  final indexMcp = lm[_Lm.INDEX_MCP];
  final pinkyMcp = lm[_Lm.PINKY_MCP];

  final awayFromPinky = _dist(thumbTip, pinkyMcp) > _dist(thumbIp, pinkyMcp) * 1.02;
  final awayFromIndex = _dist(thumbTip, indexMcp) > palmSize * 0.4;
  return awayFromPinky && awayFromIndex;
}

/// Arah jari: vektor pangkal->ujung jari tengah. Inilah pembeda yang
/// selama ini hilang: bentuk jari yang sama berarti beda bila arahnya
/// beda (3 jari tegak = angka 3, 3 jari mendatar = huruf E).
/// y layar membesar ke bawah, jadi tegak ke atas berarti dy negatif.
({double dx, double dy}) _arahJari(List<TitikTangan> lm) {
  final a = lm[_Lm.INDEX_MCP], b = lm[_Lm.INDEX_TIP];
  final c = lm[_Lm.MIDDLE_MCP], d = lm[_Lm.MIDDLE_TIP];
  final e = lm[_Lm.RING_MCP], f = lm[_Lm.RING_TIP];
  return (
    dx: ((b.x - a.x) + (d.x - c.x) + (f.x - e.x)) / 3,
    dy: ((b.y - a.y) + (d.y - c.y) + (f.y - e.y)) / 3,
  );
}
bool _jariTegak(List<TitikTangan> lm) {
  final a = _arahJari(lm);
  return a.dy < 0 && -a.dy > _abs(a.dx) * 1.15;
}
bool _jariMendatar(List<TitikTangan> lm) {
  final a = _arahJari(lm);
  return _abs(a.dx) > _abs(a.dy) * 1.15;
}
bool _jariMenurun(List<TitikTangan> lm) {
  final a = _arahJari(lm);
  return a.dy > 0 && a.dy > _abs(a.dx) * 1.15;
}
/// Sudut bukaan telunjuk-tengah (derajat): V membuka lebar dari
/// pangkalnya, angka 2 dua jari sejajar rapat.
double _sudutBukaan(List<TitikTangan> lm) {
  final ax = lm[_Lm.INDEX_TIP].x - lm[_Lm.INDEX_MCP].x;
  final ay = lm[_Lm.INDEX_TIP].y - lm[_Lm.INDEX_MCP].y;
  final bx = lm[_Lm.MIDDLE_TIP].x - lm[_Lm.MIDDLE_MCP].x;
  final by = lm[_Lm.MIDDLE_TIP].y - lm[_Lm.MIDDLE_MCP].y;
  final ma = _hypot(ax, ay), mb = _hypot(bx, by);
  if (ma < 1e-5 || mb < 1e-5) return 0;
  final cos = ((ax * bx + ay * by) / (ma * mb)).clamp(-1.0, 1.0);
  return math.acos(cos) * 180 / math.pi;
}

/**
 * Mengklasifikasikan 21 landmark tangan MediaPipe menjadi huruf BISINDO statis:
 * C, I, L, O, U, atau V. Mengembalikan null jika pose belum cocok.
 */
String? _hurufSatuTangan(
  List<TitikTangan> landmarks
) {
  if (landmarks.length < 21) return null;

  final palmSize = _dist(landmarks[_Lm.WRIST], landmarks[_Lm.MIDDLE_MCP]);
  if (palmSize < 0.01) return null;

  final thumbOut = _isThumbOut(landmarks, palmSize);

  final indexStraight = _isFingerStraight(landmarks, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP, 0.72);
  final middleStraight = _isFingerStraight(landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.68);
  final ringStraight = _isFingerStraight(landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.68);
  final pinkyStraight = _isFingerStraight(landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.65);

  final indexPipCos = _fingerStraightness(landmarks, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
  final indexTipCos = _fingerTipStraightness(landmarks, _Lm.INDEX_PIP, _Lm.INDEX_DIP, _Lm.INDEX_TIP);
  final middlePipCos = _fingerStraightness(landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);

  final thumbToIndex = _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.INDEX_TIP]) / palmSize;
  final thumbToMiddle = _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.MIDDLE_TIP]) / palmSize;
  final thumbToPinky = _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.PINKY_TIP]) / palmSize;
  final indexToMiddle = _dist(landmarks[_Lm.INDEX_TIP], landmarks[_Lm.MIDDLE_TIP]) / palmSize;
  final middleToRing = _dist(landmarks[_Lm.MIDDLE_TIP], landmarks[_Lm.RING_TIP]) / palmSize;
  final indexReach = _dist(landmarks[_Lm.WRIST], landmarks[_Lm.INDEX_TIP]) / palmSize;

  // 0. HURUF F: Ibu jari & telunjuk menempel (lingkaran OK), 3 jari lain (tengah, manis, kelingking) berdiri tegak
  // F satu tangan hanya bila 3 jari benar-benar lurus TEGAK;
  // lingkaran ibu-telunjuk dengan jari melengkung/menurun adalah
  // Q di Kamus kita, bukan F (tes Azis 21 Des 2026: Q terbaca F).
  // F Kamus dua tangan (batang + dua jari mendatar, di
  // _hurufDuaTangan). F satu tangan bukan bentuk Kamus dan
  // terlalu gampang muncul dari pose peralihan (tes Azis
  // 22 Des 2026), jadi syaratnya diperketat, bukan dilonggarkan:
  // ibu jari benar-benar menyentuh telunjuk dan tiga jari lain
  // lurus penuh tegak di atas lingkaran.
  if (
    !indexStraight &&
    _isFingerStraight(landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.88) &&
    _isFingerStraight(landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.88) &&
    _isFingerStraight(landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.86) &&
    thumbToIndex < 0.35 &&
    _jariTegak(landmarks)
  ) {
    return 'F';
  }

  // 0B. HURUF E: 3 jari lurus MENDATAR membentuk 3 garis E.
  // Tiga jari yang sama tapi TEGAK adalah angka 3, bukan E
  // (laporan Azis 21 Des 2026: 3 terbaca E karena arah jari
  // tidak pernah diperiksa).
  if (indexStraight && middleStraight && ringStraight && !pinkyStraight && _jariMendatar(landmarks)) {
    return 'E';
  }

  // 1. HURUF I (Kamus: kelingking tegak, tiga jari lain terlipat
  // ditahan ibu jari melintang di depannya). Ibu jari penahan itu
  // sering terbaca terbuka, dan syarat lama !thumbOut membunuh I
  // asli; kelingking satu-satunya jari tegak bukan L (L memakai
  // telunjuk+ibu jari). Kelingking pendek dan sering agak
  // melengkung, jadi dipakai terbuka longgar + ujungnya paling
  // atas di antara ujung jari.
  {
    final pnkOpen = _isFingerOpenRelaxed(
        landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final idxFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkTip = landmarks[_Lm.PINKY_TIP];
    if (pnkOpen && idxFold && midFold && rngFold &&
        pnkTip.y < landmarks[_Lm.PINKY_MCP].y - palmSize * 0.3 &&
        pnkTip.y <= landmarks[_Lm.INDEX_TIP].y + palmSize * 0.15 &&
        pnkTip.y <= landmarks[_Lm.MIDDLE_TIP].y + palmSize * 0.15) {
      return 'I';
    }
  }

  // 1C. HURUF R (Kamus: telunjuk-tengah menyilang, diam, bukan
  // gerakan): jari menyilang sering tidak lurus penuh, jadi
  // syarat lurus ketat di bawah menolaknya. Longgar: dua jari
  // terbuka, manis/kelingking terlipat, ujung menyilang pangkal.
  {
    final idxOpen = _isFingerOpenRelaxed(landmarks, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midOpen = _isFingerOpenRelaxed(landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngFold = _isFingerFoldedRelaxed(landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkFold = _isFingerFoldedRelaxed(landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final mcpDx = landmarks[_Lm.INDEX_MCP].x - landmarks[_Lm.MIDDLE_MCP].x;
    final tipDx = landmarks[_Lm.INDEX_TIP].x - landmarks[_Lm.MIDDLE_TIP].x;
    // Menyilang di sendi tengah: urutan ujung belum tentu
    // berbalik, tapi segmen pangkal->ujung kedua jari berpotongan.
    // U/V/2 sejajar tidak pernah berpotongan.
    final silang = _segmentIntersectionParams(
      landmarks[_Lm.INDEX_MCP], landmarks[_Lm.INDEX_TIP],
      landmarks[_Lm.MIDDLE_MCP], landmarks[_Lm.MIDDLE_TIP]);
    final segmenSilang = !silang.parallel &&
        silang.t >= 0.2 && silang.t <= 1.05 &&
        silang.u >= 0.2 && silang.u <= 1.05;
    final ujungKeAtas =
        landmarks[_Lm.INDEX_TIP].y <
                landmarks[_Lm.INDEX_MCP].y - palmSize * 0.3 ||
            landmarks[_Lm.MIDDLE_TIP].y <
                landmarks[_Lm.MIDDLE_MCP].y - palmSize * 0.3;
    // Penjaga R: pada H/W titik tengah terbaca jauh menyamping
    // dan ibu jari jauh dari ujung telunjuk; R asli ibu jarinya
    // dekat telunjuk/tengah yang menyilang.
    final rMungkin = !(thumbToIndex > 1.0 && indexToMiddle > 1.25);
    if (rMungkin && idxOpen && midOpen && rngFold && pnkFold && ujungKeAtas &&
        ((mcpDx * tipDx < 0 && _sudutBukaan(landmarks) >= 6) ||
            segmenSilang)) {
      return 'R';
    }
    // R Kamus jari menyilang mengarah ke kamera/depan, jadi
    // telunjuk-tengah tampak memendek dan syarat terbuka gagal.
    // Tandanya: sendi tengah kedua jari menjauh dari pangkal,
    // ujungnya berdekatan dan menyilang, manis/kelingking terlipat.
    final wrist = landmarks[_Lm.WRIST];
    final sendiMenjauh =
        _dist(wrist, landmarks[_Lm.INDEX_PIP]) >
                _dist(wrist, landmarks[_Lm.INDEX_MCP]) * 1.08 &&
            _dist(wrist, landmarks[_Lm.MIDDLE_PIP]) >
                _dist(wrist, landmarks[_Lm.MIDDLE_MCP]) * 1.08;
    if (rMungkin && sendiMenjauh && rngFold && pnkFold && ujungKeAtas &&
        indexToMiddle < 1.15 && thumbToIndex < 0.34 &&
        mcpDx * tipDx < 0) {
      return 'R';
    }
    // R Kamus (video): telunjuk-tengah menyilang di kedalaman,
    // ujung keduanya RAPAT bertemu dan ibu jari menyentuh ujung
    // telunjuk; urutan ujung di layar belum tentu berbalik jadi
    // syarat menyilang 2D di atas gagal (tes Azis 22 Des 2026:
    // R tidak terbaca). U ujung tengahnya jauh/terlipat, V ujung
    // menganga jauh, 2 ibu jari menahan jari terlipat di bawah.
    if (rMungkin && idxOpen && midOpen && rngFold && pnkFold && ujungKeAtas &&
        indexToMiddle < 0.38 && thumbToIndex < 0.45 &&
        _sudutBukaan(landmarks) < 25) {
      return 'R';
    }
    // R menyilang mengarah kamera: telunjuk tampak melengkung
    // pendek (kosinus rendah), tengah terlipat menyilang di
    // depannya, ibu jari rapat di ujung telunjuk. U telunjuknya
    // lurus penuh, jadi tidak tertangkap aturan ini.
    final midCosR = _fingerStraightness(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    if (rMungkin && indexPipCos < 0.65 && midCosR < 0.2 && rngFold && pnkFold &&
        landmarks[_Lm.INDEX_TIP].y <
            landmarks[_Lm.INDEX_MCP].y - palmSize * 0.35 &&
        thumbToIndex < 0.4 && _sudutBukaan(landmarks) > 60) {
      return 'R';
    }
    // R foto Kamus: telunjuk lurus diagonal, tengah terlipat
    // menyilang DI BAWAH telunjuk sehingga urutan ujungnya
    // berbalik jelas terhadap pangkalnya, ibu jari ikut diagonal
    // di samping telunjuk. Bentuk ini tertangkap U Kamus
    // (ibu jari+telunjuk tegak) karena ibu jarinya ikut naik;
    // U asli urutan ujungnya tidak berbalik, L/V/2 ujungnya
    // searah pangkalnya (tes Azis 22 Des 2026: R tidak terbaca).
    final midFoldR = _isFingerFoldedRelaxed(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    if (rMungkin && idxOpen && midFoldR && rngFold && pnkFold && ujungKeAtas &&
        mcpDx * tipDx < 0 && _abs(tipDx) > palmSize * 0.35) {
      return 'R';
    }
  }

  // 1D. HURUF O & Q lingkaran: ibu jari dekat ujung telunjuk
  // dan tengah, jari mengarah menyamping/menurun, bukan tegak.
  // Dicek sebelum R/U/V karena jari Q yang melengkung sering
  // lolos syarat lurus dan tertangkap angka 2. O: jari lain
  // terlipat rapat (kosinus rendah). Q: jari tengah/manis
  // melengkung memanjang di atas lingkaran (kosinus sedang).
  {
    final midCos = _fingerStraightness(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngCos = _fingerStraightness(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final wrist = landmarks[_Lm.WRIST];
    final tengahMemanjang =
        _dist(wrist, landmarks[_Lm.MIDDLE_TIP]) >
            _dist(wrist, landmarks[_Lm.MIDDLE_MCP]) * 1.2;
    if (thumbToIndex < 0.65 && thumbToMiddle < 0.75 &&
        indexPipCos < 0.88 && !_jariTegak(landmarks) &&
        landmarks[_Lm.INDEX_TIP].y >
            landmarks[_Lm.INDEX_MCP].y - palmSize * 0.35) {
      // Q foto Kamus tengah/manis melengkung memanjang di atas
      // lingkaran (kosinus 0,58/0,51), O foto Kamus keduanya
      // terlipat rapat (0,14/0,09). Ambang lama 0,42 dua-duanya
      // menolak Q yang jarinya lebih terlipat dan menyisakan
      // kosong (tes Azis 22 Des 2026: Q tidak terbaca), jadi
      // pembedanya jumlah kosinus tengah+manis.
      if (tengahMemanjang && midCos + rngCos >= 0.78) {
        return 'Q';
      }
      if (midCos + rngCos < 0.78 && indexReach > 0.8) {
        return 'O';
      }
    }
  }

  // 1D2. HURUF U Kamus: ibu jari + telunjuk sama-sama TEGAK
  // membentuk U, tengah/manis/kelingking terlipat. Aturan lama
  // mencari telunjuk+tengah, jadi U Kamus tidak pernah terbaca
  // (tes Azis 22 Des 2026). L ibu jarinya mendatar menyamping,
  // 1 ibu jarinya terlipat menahan jari, R tengahnya menyilang
  // ujungnya rapat ke telunjuk.
  {
    final midFoldU = _isFingerFoldedRelaxed(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngFoldU = _isFingerFoldedRelaxed(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkFoldU = _isFingerFoldedRelaxed(
        landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final ibuDx = landmarks[_Lm.THUMB_TIP].x - landmarks[_Lm.THUMB_MCP].x;
    final ibuDy = landmarks[_Lm.THUMB_TIP].y - landmarks[_Lm.THUMB_MCP].y;
    final ibuTegak = ibuDy < -palmSize * 0.28 &&
        -ibuDy > _abs(ibuDx) * 1.1 &&
        landmarks[_Lm.THUMB_TIP].y <
            landmarks[_Lm.INDEX_MCP].y + palmSize * 0.1;
    if (indexStraight && midFoldU && rngFoldU && pnkFoldU && ibuTegak &&
        landmarks[_Lm.INDEX_TIP].y <
            landmarks[_Lm.INDEX_MCP].y - palmSize * 0.4 &&
        indexToMiddle > 0.45) {
      return 'U';
    }
  }

  // 1E. HURUF U menempel: telunjuk+tengah rapat menempel sering
  // dibaca MediaPipe sebagai satu jari tegak dengan ujung tengah
  // di sepanjang telunjuk dan ibu jari dekat ujung telunjuk,
  // sehingga syarat dua jari lurus gagal dan U kosong. R sudah
  // dicek menyilang di atas; L ibu jarinya jauh menganga.
  {
    final rngFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final tengahDiSepanjangTelunjuk = _pointToSegment(
            landmarks[_Lm.MIDDLE_TIP],
            landmarks[_Lm.INDEX_MCP],
            landmarks[_Lm.INDEX_TIP])
        .dist /
        palmSize;
    if (indexStraight && !middleStraight && rngFold && pnkFold &&
        landmarks[_Lm.INDEX_TIP].y < landmarks[_Lm.INDEX_MCP].y &&
        tengahDiSepanjangTelunjuk < 0.45 &&
        thumbToIndex < 0.6) {
      return 'U';
    }
  }

  // 2. HURUF R, U & V: Telunjuk & jari tengah berdiri lurus, jari manis & kelingking terlipat
  if (indexStraight && middleStraight && !ringStraight && !pinkyStraight) {
    final mcpDx = landmarks[_Lm.INDEX_MCP].x - landmarks[_Lm.MIDDLE_MCP].x;
    final tipDx = landmarks[_Lm.INDEX_TIP].x - landmarks[_Lm.MIDDLE_TIP].x;
    final crossedBySign = mcpDx * tipDx < 0;
    final crossInter = _segmentIntersectionParams(
      landmarks[_Lm.INDEX_MCP],
      landmarks[_Lm.INDEX_TIP],
      landmarks[_Lm.MIDDLE_MCP],
      landmarks[_Lm.MIDDLE_TIP]
    );
    final crossedBySeg =
      !crossInter.parallel &&
      crossInter.t >= 0.1 &&
      crossInter.t <= 0.95 &&
      crossInter.u >= 0.1 &&
      crossInter.u <= 0.95;

    if ((crossedBySign || crossedBySeg) &&
        !(thumbToIndex > 1.0 && indexToMiddle > 1.25)) {
      return 'R';
    }
    // V membuka lebar dari pangkal (sudut besar); angka 2/U dua
    // jari sejajar dan ibu jari menahan jari yang terlipat.
    // Ambang jarak ujung saja (0,34) membuat 2 yang agak terbuka
    // terbaca V (laporan Azis 21 Des 2026).
    final ibuMenahan = _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.RING_MCP]) / palmSize < 0.55 ||
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.PINKY_MCP]) / palmSize < 0.55;
    // V Kamus: dua jari menganga lebar. Ibu jari V memang dekat
    // pangkal manis yang terlipat, jadi syarat !ibuMenahan
    // membunuh V asli (tes Azis: V tidak terbaca). Sudut bukaan
    // besar = V apa pun ibu jarinya; 2/U dua jari sejajar.
    // V Kamus menganga lebar; U Kamus dua jari tegak renggang
    // sedang dan sejajar. Ambang V lama 22 derajat menangkap U
    // asli (tes Azis 22 Des 2026: U tidak terbaca).
    final sudut = _sudutBukaan(landmarks);
    // Pembeda 2 lawan V dari media Kamus (tes Azis 22 Des 2026:
    // 2 tidak terbaca): sudut bukaan keduanya sama-sama 24-31
    // derajat, jadi ambang sudut lama menangkap 2 Kamus sebagai
    // V. Bedanya di jari terlipat dan ibu jari: V manis/
    // kelingking terlipat rapat (kosinus -0,85..-1,0) dan ibu
    // jari menempel pangkal manis (jarak < 0,3 palm); angka 2
    // jari terlipatnya mengarah kamera (kosinus +0,67..+0,99)
    // dan ibu jari menahan ujung jari terlipat, jauh dari
    // pangkal manis (jarak 0,57-0,68 palm).
    final ringCos = _fingerStraightness(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final ibuKePangkalManis =
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.RING_MCP]) / palmSize;
    final bentukV = ibuKePangkalManis < 0.42 || ringCos < -0.4;
    if ((sudut >= 30 || (indexToMiddle >= 0.65 && sudut >= 24)) &&
        bentukV) {
      return 'V';
    }
    // Angka 2: ibu jari menahan UJUNG manis/kelingking terlipat.
    // U: ibu jari terlipat di telapak dekat pangkal jari, bukan
    // di ujung jari terlipat. Jarak ke pangkal (ibuMenahan lama)
    // sama pada keduanya, jadi bukan pembeda.
    final ibuDiUjungTerlipat =
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.RING_TIP]) / palmSize < 0.5 ||
            _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.PINKY_TIP]) / palmSize < 0.5;
    // U Kamus: telunjuk+tengah RAPAT sejajar menempel. Angka 2
    // Kamus: dua jari renggang seperti V kecil, ibu jari
    // menahan jari terlipat. V: menganga lebar. Aturan lama
    // memilih 2 untuk pose rapat, jadi U tidak terbaca.
    if (sudut < 13 && indexToMiddle < 0.42) return 'U';
    if (bentukV && sudut >= 22) return 'V';
    if (ibuDiUjungTerlipat && sudut < 34) return '2';
    if (sudut >= 24 && !ibuMenahan && bentukV) return 'V';
    // Bawaan lama mengembalikan U untuk semua sisa pose, jadi 2
    // yang ibu jarinya tidak persis di ujung terlipat selalu
    // kalah jadi U (huruf menang dari model angka di view
    // model). Pose renggang sedang dengan ibu jari menahan
    // jari terlipat adalah 2; U hanya yang rapat sejajar.
    if (sudut >= 16 && (ibuMenahan || ibuKePangkalManis < 0.75)) {
      return '2';
    }
    return 'U';
  }

  // 2B. HURUF U longgar: telunjuk+tengah terbuka longgar tegak
  // sejajar renggang sedang, manis/kelingking terlipat, ibu jari
  // di telapak. Syarat lurus ketat di atas menolak U yang jarinya
  // agak melengkung. Sudut besar tetap V, menyilang sudah R di
  // atas, ibu jari di ujung terlipat + rapat tetap angka 2.
  {
    final idxOpen = _isFingerOpenRelaxed(
        landmarks, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midOpen = _isFingerOpenRelaxed(
        landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkFold = _isFingerFoldedRelaxed(
        landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final sudut = _sudutBukaan(landmarks);
    final tegak = landmarks[_Lm.INDEX_TIP].y < landmarks[_Lm.INDEX_MCP].y &&
        landmarks[_Lm.MIDDLE_TIP].y < landmarks[_Lm.MIDDLE_MCP].y;
    if (idxOpen && midOpen && rngFold && pnkFold && tegak &&
        sudut < 16 && indexToMiddle < 0.5) {
      return 'U';
    }
    // Angka 2 longgar: telunjuk+tengah terbuka longgar tegak
    // renggang sedang, manis/kelingking terlipat, ibu jari
    // menahan jari terlipat. Syarat lurus ketat di atas
    // menolak 2 yang jarinya agak melengkung/miring ke kamera,
    // lalu model angka v2 menolaknya juga dan tampil kosong
    // (tes Azis 22 Des 2026). V dijaga pembeda lipatan/pangkal
    // manis yang sama seperti cabang ketat; menyilang sudah
    // R di atas; rapat sejajar sudah U di atas.
    final ringCos2 = _fingerStraightness(
        landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final ibuKePangkalManis2 =
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.RING_MCP]) / palmSize;
    final ibuMenahan2 =
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.RING_TIP]) /
                palmSize <
            0.65 ||
        _dist(landmarks[_Lm.THUMB_TIP], landmarks[_Lm.PINKY_TIP]) /
                palmSize <
            0.65 ||
        ibuKePangkalManis2 < 0.75;
    final menyilang2 =
        (landmarks[_Lm.INDEX_MCP].x - landmarks[_Lm.MIDDLE_MCP].x) *
                (landmarks[_Lm.INDEX_TIP].x - landmarks[_Lm.MIDDLE_TIP].x) <
            0;
    if (idxOpen && midOpen && rngFold && pnkFold && tegak &&
        !menyilang2 &&
        sudut >= 13 &&
        sudut < 34 &&
        indexToMiddle >= 0.42 &&
        ibuMenahan2 &&
        !(ibuKePangkalManis2 < 0.42 || ringCos2 < -0.4)) {
      return '2';
    }
  }

  // 4. HURUF L: Telunjuk berdiri LURUS penuh (tidak melengkung) & ibu jari terbuka 90°, 3 jari lain terlipat
  final indexVeryStraight = indexStraight && indexPipCos > 0.82 && indexTipCos > 0.78;
  if (
    indexVeryStraight &&
    thumbOut &&
    !middleStraight &&
    !ringStraight &&
    !pinkyStraight &&
    thumbToIndex > 0.75
  ) {
    return 'L';
  }

  // 5A. HURUF C (Gaya BISINDO 1 jari): Ibu jari & telunjuk melengkung membentuk huruf C, 3 jari lain terlipat
  final indexCurvedForC =
    indexReach > 0.85 && (indexPipCos <= 0.85 || indexTipCos <= 0.82);
  if (
    indexCurvedForC &&
    !middleStraight &&
    !ringStraight &&
    !pinkyStraight &&
    thumbToIndex >= 0.42 &&
    thumbToIndex <= 1.45
  ) {
    return 'C';
  }

  // 5B. HURUF C (Gaya 4 jari melengkung bersamaan): semua jari merapat melengkung dengan celah terbuka terhadap ibu jari
  final fingersGrouped = indexToMiddle < 0.5 && middleToRing < 0.52;
  final fingersCurved = indexPipCos < 0.9 || middlePipCos < 0.9;
  if (
    fingersGrouped &&
    fingersCurved &&
    indexReach > 0.85 &&
    thumbToIndex >= 0.42 &&
    thumbToIndex <= 1.45 &&
    thumbToMiddle >= 0.38 &&
    thumbToMiddle <= 1.5
  ) {
    return 'C';
  }

  return null;
}

/** Jarak minimum dari titik P ke segmen garis A-B serta parameter proyeksi t in [0, 1] */
({double dist, double t}) _pointToSegment(TitikTangan p, TitikTangan a, TitikTangan b) {
  final vx = b.x - a.x;
  final vy = b.y - a.y;
  final lenSq = vx * vx + vy * vy;
  if (lenSq < 1e-8) return (dist: _dist(p, a), t: 0.0);
  final rawT = ((p.x - a.x) * vx + (p.y - a.y) * vy) / lenSq;
  final t = math.max(0.0, math.min(1.0, rawT));
  final projX = a.x + t * vx;
  final projY = a.y + t * vy;
  return (dist: _hypot(p.x - projX, p.y - projY), t: t);
}

/** Mengecek perpotongan 2 segmen 2D (A1-A2 dan B1-B2) dan mengembalikan parameter t, u */
({double t, double u, bool parallel}) _segmentIntersectionParams(TitikTangan a1, TitikTangan a2, TitikTangan b1, TitikTangan b2) {
  final rX = a2.x - a1.x;
  final rY = a2.y - a1.y;
  final sX = b2.x - b1.x;
  final sY = b2.y - b1.y;
  final denom = rX * sY - rY * sX;
  if (_abs(denom) < 1e-6) {
    return (t: -1.0, u: -1.0, parallel: true);
  }
  final qpX = b1.x - a1.x;
  final qpY = b1.y - a1.y;
  final t = (qpX * sY - qpY * sX) / denom;
  final u = (qpX * rY - qpY * rX) / denom;
  return (t: t, u: u, parallel: false);
}

/**
 * Mengklasifikasikan gestur 2 tangan BISINDO (Unit 2): A, T, dan X.
 * Hanya dipanggil saat MediaPipe mendeteksi 2 tangan bersamaan, sehingga
 * tidak pernah mengganggu akurasi 6 huruf 1-tangan di Unit 1.
 */
bool _isHandFormingV(List<TitikTangan> lm) {
  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  if (palm < 0.01) return false;
  final idx = _isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP, 0.55);
  final mid = _isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.55);
  final rng = _isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.72);
  final pnk = _isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.72);
  final spread = _dist(lm[_Lm.INDEX_TIP], lm[_Lm.MIDDLE_TIP]) / palm;
  return idx && mid && !rng && !pnk && spread >= 0.16;
}

bool _isHandSingleIndex(List<TitikTangan> lm) {
  final idx = _isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP, 0.45);
  final mid = _isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.68);
  final rng = _isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.72);
  final pnk = _isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.72);
  return idx && !mid && !rng && !pnk;
}

/** Jari terbuka dengan toleransi perspektif/kemiringan (khusus telapak datar M & N) */
bool _isFingerOpenRelaxed(
  List<TitikTangan> lm,
  int mcpIdx,
  int pipIdx,
  int tipIdx
) {
  final wrist = lm[_Lm.WRIST];
  final tipDist = _dist(wrist, lm[tipIdx]);
  final pipDist = _dist(wrist, lm[pipIdx]);
  final mcpDist = _dist(wrist, lm[mcpIdx]);
  final cos = _fingerStraightness(lm, mcpIdx, pipIdx, tipIdx);

  return tipDist > pipDist * 0.96 && tipDist > mcpDist * 1.02 && cos > 0.12;
}

/** Jari terlipat dengan toleransi untuk 2 tangan (M & N) */
bool _isFingerFoldedRelaxed(
  List<TitikTangan> lm,
  int mcpIdx,
  int pipIdx,
  int tipIdx
) {
  final wrist = lm[_Lm.WRIST];
  final tipDist = _dist(wrist, lm[tipIdx]);
  final pipDist = _dist(wrist, lm[pipIdx]);
  final cos = _fingerStraightness(lm, mcpIdx, pipIdx, tipIdx);

  return tipDist < pipDist * 1.08 || cos < 0.28;
}

bool _isHandOpenPalm(List<TitikTangan> lm) {
  final idx = _isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
  final mid = _isFingerOpenRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
  final rng = _isFingerOpenRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
  final pnk = _isFingerOpenRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
  final openCount = (idx ? 1 : 0) + (mid ? 1 : 0) + (rng ? 1 : 0) + (pnk ? 1 : 0);
  // Telapak terbuka: kelingking ikut terbuka + minimal 3 dari 4 jari terbuka (tahan perspektif datar & oklusi parsial)
  return pnk && openCount >= 3;
}

bool _isHandThreeFingers(List<TitikTangan> lm) {
  final idx = _isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
  final mid = _isFingerOpenRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
  final rng = _isFingerOpenRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
  final pnkFolded = _isFingerFoldedRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
  return idx && mid && rng && pnkFolded;
}

bool _isHandTwoFingers(List<TitikTangan> lm) {
  final idx = _isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
  final mid = _isFingerOpenRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
  final rngFolded = _isFingerFoldedRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
  final pnkFolded = _isFingerFoldedRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
  return idx && mid && rngFolded && pnkFolded;
}

/** Tangan mengepal rapat (4 jari terlipat ketat ke arah telapak — khusus huruf G) */
bool _isHandClosedFist(List<TitikTangan> lm) {
  final wrist = lm[_Lm.WRIST];
  final pairs = <List<int>>[
    [_Lm.INDEX_PIP, _Lm.INDEX_TIP],
    [_Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP],
    [_Lm.RING_PIP, _Lm.RING_TIP],
    [_Lm.PINKY_PIP, _Lm.PINKY_TIP],
  ];
  return pairs.every((pair) { final pip = pair[0]; final tip = pair[1]; return _dist(wrist, lm[tip]) < _dist(wrist, lm[pip]) * 1.05; });
}

String? _hurufDuaTangan(
  List<TitikTangan> handA,
  List<TitikTangan> handB
) {
  if (handA.length < 21 || handB.length < 21) return null;

  final palmA = _dist(handA[_Lm.WRIST], handA[_Lm.MIDDLE_MCP]);
  final palmB = _dist(handB[_Lm.WRIST], handB[_Lm.MIDDLE_MCP]);
  final avgPalm = (palmA + palmB) / 2;
  final maxPalm = math.max(palmA, palmB);
  if (avgPalm < 0.01) return null;

  // 000A. HURUF A (Kamus: kedua telunjuk diagonal naik ujungnya
  // bertemu di puncak, kedua ibu jari MENDATAR ujungnya bertemu
  // di bawahnya membentuk segitiga, jari lain terlipat). Tanpa
  // cek ini A tertangkap aturan lengkung D/P/Q di bawah: satu
  // tangan A terbaca tangan lengkung dan tangan satunya batang
  // miring, jadi A muncul sebagai D/Q (foto dan video Kamus,
  // tes Azis 22 Des 2026: A tidak terbaca). X ibu jarinya tidak
  // mendatar dan ujung ibu jarinya jauh; H telunjuknya tegak
  // dan ujungnya jauh; D satu telunjuknya tegak.
  {
    bool sisiA(List<TitikTangan> h) {
      final dx = h[_Lm.INDEX_TIP].x - h[_Lm.INDEX_MCP].x;
      final dy = h[_Lm.INDEX_TIP].y - h[_Lm.INDEX_MCP].y;
      final ibuDx = h[_Lm.THUMB_TIP].x - h[_Lm.THUMB_MCP].x;
      final ibuDy = h[_Lm.THUMB_TIP].y - h[_Lm.THUMB_MCP].y;
      return _isHandSingleIndex(h) &&
          dy < -maxPalm * 0.3 &&
          _abs(dx) > maxPalm * 0.3 &&
          _abs(ibuDx) > _abs(ibuDy) * 1.4 &&
          h[_Lm.THUMB_TIP].y > h[_Lm.INDEX_TIP].y + maxPalm * 0.4;
    }

    final dxA = handA[_Lm.INDEX_TIP].x - handA[_Lm.INDEX_MCP].x;
    final dxB = handB[_Lm.INDEX_TIP].x - handB[_Lm.INDEX_MCP].x;
    final silangA = _segmentIntersectionParams(handA[_Lm.INDEX_MCP],
        handA[_Lm.INDEX_TIP], handB[_Lm.INDEX_MCP], handB[_Lm.INDEX_TIP]);
    final menyilangTengah = !silangA.parallel &&
        silangA.t >= 0.15 &&
        silangA.t <= 0.9 &&
        silangA.u >= 0.15 &&
        silangA.u <= 0.9;
    if (sisiA(handA) && sisiA(handB) && dxA * dxB < 0 && !menyilangTengah &&
        _dist(handA[_Lm.INDEX_TIP], handB[_Lm.INDEX_TIP]) / maxPalm < 0.7 &&
        _dist(handA[_Lm.THUMB_TIP], handB[_Lm.THUMB_TIP]) / maxPalm < 0.85 &&
        _dist(handA[_Lm.INDEX_MCP], handB[_Lm.INDEX_MCP]) / maxPalm >
            _dist(handA[_Lm.INDEX_TIP], handB[_Lm.INDEX_TIP]) / maxPalm + 0.3) {
      return 'A';
    }
  }

  // 000B. HURUF Q dua tangan (video Kamus: satu tangan lengkung
  // telunjuk mendatar/diagonal di atas, ibu jari mendatar di
  // bawahnya celahnya lebar, tengah/manis terlipat; telunjuk
  // tangan lain MIRING menyentuh lengkung dari bawah sebagai
  // ekor Q). Batang ekor ini jari lainnya sering terbaca terbuka
  // karena mengarah kamera, jadi syarat telunjuk-tunggal di
  // lingkaran batang bawah menolaknya dan Q jatuh jadi angka
  // (tes Azis 22 Des 2026: Q tidak terbaca). D batangnya tegak
  // lurus, bukan miring; X ibu jari tangan lengkungnya tidak
  // mendatar; A sudah dicek di atas dan celah ibu-telunjuknya
  // lebih lebar.
  for (var i = 0; i < 2; i++) {
    final lengkung = i == 0 ? handA : handB;
    final ekor = i == 0 ? handB : handA;
    final palmLengkung = _dist(lengkung[_Lm.WRIST], lengkung[_Lm.MIDDLE_MCP]);
    if (palmLengkung < 0.01) continue;
    final idxDx = lengkung[_Lm.INDEX_TIP].x - lengkung[_Lm.INDEX_MCP].x;
    final idxDy = lengkung[_Lm.INDEX_TIP].y - lengkung[_Lm.INDEX_MCP].y;
    final ibuDx = lengkung[_Lm.THUMB_TIP].x - lengkung[_Lm.THUMB_MCP].x;
    final ibuDy = lengkung[_Lm.THUMB_TIP].y - lengkung[_Lm.THUMB_MCP].y;
    final celah = _dist(lengkung[_Lm.THUMB_TIP], lengkung[_Lm.INDEX_TIP]) /
        palmLengkung;
    final palmEkor = _dist(ekor[_Lm.WRIST], ekor[_Lm.MIDDLE_MCP]);
    final celahEkor = palmEkor < 0.01
        ? 0.0
        : _dist(ekor[_Lm.THUMB_TIP], ekor[_Lm.INDEX_TIP]) / palmEkor;
    final ekorDx = ekor[_Lm.INDEX_TIP].x - ekor[_Lm.INDEX_MCP].x;
    final ekorDy = ekor[_Lm.INDEX_TIP].y - ekor[_Lm.INDEX_MCP].y;
    if (_isFingerOpenRelaxed(
            lengkung, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
        _isFingerFoldedRelaxed(
            lengkung, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
        _isFingerFoldedRelaxed(
            lengkung, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
        _abs(idxDx) > _abs(idxDy) * 0.9 &&
        _abs(ibuDx) > _abs(ibuDy) * 1.5 &&
        lengkung[_Lm.THUMB_TIP].y >
            lengkung[_Lm.INDEX_TIP].y + maxPalm * 0.1 &&
        celah >= 0.55 &&
        celah <= 1.12 &&
        // S kedua tangannya lengkung C (celah ekor sempit);
        // ekor Q telunjuk tunggal ibu jarinya jauh dari ujung.
        celahEkor > 1.15 &&
        ekorDy < -maxPalm * 0.18 &&
        _abs(ekorDx) > _abs(ekorDy) * 0.45 &&
        math.min(
                _dist(ekor[_Lm.INDEX_TIP], lengkung[_Lm.THUMB_TIP]),
                _dist(ekor[_Lm.INDEX_TIP], lengkung[_Lm.INDEX_TIP])) /
            maxPalm <
        1.25) {
      return 'Q';
    }
  }

  // 000. HURUF G (2 Tangan): Dua kepalan tangan bertumpuk vertikal atas-bawah
  if (_isHandClosedFist(handA) && _isHandClosedFist(handB)) {
    final cA = handA[_Lm.MIDDLE_MCP];
    final cB = handB[_Lm.MIDDLE_MCP];
    final dx = _abs(cA.x - cB.x);
    final dy = _abs(cA.y - cB.y);
    final fistDist = _dist(cA, cB) / maxPalm;
    if (dy > dx * 0.7 && fistDist < 2.2) {
      return 'G';
    }
  }

  // 00. HURUF M & N (2 Tangan): Satu telapak terbuka (minimal 3 jari + kelingking) + 3 jari (M) atau 2 jari (N) tangan lain di dekat/atasnya
  final aOpen = _isHandOpenPalm(handA);
  final bOpen = _isHandOpenPalm(handB);
  if ((aOpen && !bOpen) || (bOpen && !aOpen)) {
    final palmHand = aOpen ? handA : handB;
    final topHand = aOpen ? handB : handA;
    final palmAnchors = [
      palmHand[_Lm.WRIST],
      palmHand[_Lm.INDEX_MCP],
      palmHand[_Lm.MIDDLE_MCP],
      palmHand[_Lm.RING_MCP],
      palmHand[_Lm.MIDDLE_PIP],
    ];
    final topProbes = [
      topHand[_Lm.INDEX_TIP],
      topHand[_Lm.MIDDLE_TIP],
      topHand[_Lm.INDEX_PIP],
      topHand[_Lm.MIDDLE_PIP],
    ];
    var minDist = double.infinity;
    for (final p in topProbes) {
      for (final a in palmAnchors) {
        final d = _dist(p, a);
        if (d < minDist) minDist = d;
      }
    }
    // Pembeda M/N asli lawan angka 8/9 (laporan Azis 21 Des 2026:
    // 8 terbaca N, 9 terbaca M): pada M/N jari tangan atas
    // menempel di telapak, ujungnya mengarah turun/mendatar; pada
    // 8/9 jari tangan atas TEGAK ke atas di samping telapak
    // terbuka (5+3 dan 5+4). Jari tegak bukan M/N, biar jatuh ke
    // hitung jari angka dua tangan.
    // M/N Kamus: jari tangan atas menempel di telapak, pergelangan
    // tangan atas di BAWAH pergelangan telapak. Angka 8/9: kedua
    // pergelangan sejajar dan jari digit tegak di samping.
    final pergelanganBawah =
        topHand[_Lm.WRIST].y > palmHand[_Lm.WRIST].y + maxPalm * 0.25;
    if (minDist / maxPalm < 2.4 &&
        (pergelanganBawah || !_jariTegak(topHand))) {
      if (_isHandThreeFingers(topHand)) return 'M';
      if (_isHandTwoFingers(topHand)) return 'N';
    }
  }

  // 00B. Huruf dua tangan dari Kamus kita (foto tiap huruf),
  // dicek sebelum aturan K/Y generik yang menebak F/H jadi K/Y
  // (tes Azis 21 Des 2026). Polanya: satu telunjuk tegak sebagai
  // batang, tangan lain membentuk bagian keduanya.
  for (var i = 0; i < 2; i++) {
    final batang = i == 0 ? handA : handB;
    final lain = i == 0 ? handB : handA;
    if (!_isHandSingleIndex(batang)) continue;
    final bBase = batang[_Lm.INDEX_MCP];
    final bTip = batang[_Lm.INDEX_TIP];
    if (!(bTip.y < bBase.y && _abs(bTip.y - bBase.y) > _abs(bTip.x - bBase.x) * 0.55)) continue;
    final lainPalm = _dist(lain[_Lm.WRIST], lain[_Lm.MIDDLE_MCP]);
    if (lainPalm < 0.01) continue;
    bool terbuka(int m, int pp, int t) => _isFingerOpenRelaxed(lain, m, pp, t);
    bool terlipat(int m, int pp, int t) => _isFingerFoldedRelaxed(lain, m, pp, t);
    final idxL = terbuka(_Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midL = terbuka(_Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngL = terbuka(_Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final idxDx = lain[_Lm.INDEX_TIP].x - lain[_Lm.INDEX_MCP].x;
    final idxDy = lain[_Lm.INDEX_TIP].y - lain[_Lm.INDEX_MCP].y;
    final midDx = lain[_Lm.MIDDLE_TIP].x - lain[_Lm.MIDDLE_MCP].x;
    final midDy = lain[_Lm.MIDDLE_TIP].y - lain[_Lm.MIDDLE_MCP].y;
    final rngDx = lain[_Lm.RING_TIP].x - lain[_Lm.RING_MCP].x;
    final rngDy = lain[_Lm.RING_TIP].y - lain[_Lm.RING_MCP].y;
    final idxMendatar = _abs(idxDx) > _abs(idxDy) * 1.1;
    final midMendatar = _abs(midDx) > _abs(midDy) * 1.1;
    final rngMendatar = _abs(rngDx) > _abs(rngDy) * 1.1;
    final idxMenurun = idxDy > _abs(idxDx) * 0.45;
    final midMenurun = midDy > _abs(midDx) * 0.45;
    double keBatang(TitikTangan t) =>
        _pointToSegment(t, bBase, bTip).dist / maxPalm;
    final dekatBatang = keBatang(lain[_Lm.INDEX_TIP]) < 1.7 ||
        keBatang(lain[_Lm.MIDDLE_TIP]) < 1.7 ||
        _dist(lain[_Lm.THUMB_TIP], bTip) / maxPalm < 1.4 ||
        _dist(lain[_Lm.WRIST], bTip) / maxPalm < 1.4;
    if (!dekatBatang) continue;
    final batangDx = bTip.x - bBase.x;
    final batangDy = bTip.y - bBase.y;
    final batangTegak = _abs(batangDy) > _abs(batangDx) * 1.15;
    final idxCosL = _fingerStraightness(
        lain, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midCosL = _fingerStraightness(
        lain, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngCosL = _fingerStraightness(
        lain, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final lengkungAwal =
        _dist(lain[_Lm.THUMB_TIP], lain[_Lm.INDEX_TIP]) / lainPalm;
    // D/P/Q Kamus dicek SEBELUM B: tangan lengkungnya tengah dan
    // manis TERLIPAT (kosinus rendah), telunjuk mendatar di atas,
    // ibu jari di bawahnya membentuk lengkung menyentuh batang.
    // B terbuka longgar lama menangkap D/P/Q karena jari
    // terlipat yang memanjang menyamping lolos syarat terbuka
    // longgar (tes Azis 22 Des 2026: B mudah muncul saat D/P/Q,
    // D tidak terbaca). P lengkung kecil di atas ujung batang;
    // D lengkung lebar di samping batang tegak, ibu jari jauh
    // di bawah ujung batang; Q batang miring diagonal menyentuh
    // lengkung dari bawah samping (ekor Q).
    // T dicek sebelum lengkung: telunjuk mendatar lurus penuh
    // menyentuh ujung batang dan ibu jari jauh dari ujung
    // telunjuk. Telunjuk mendatar T ujungnya sejajar atau turun
    // dari pangkalnya (foto/video Kamus dy >= 0); lengkung D
    // telunjuknya diagonal NAIK menyentuh ujung batang
    // (dy negatif besar). Ambang lama |dy| < 0,38|dx| menangkap
    // diagonal D sebagai T (video Kamus D terbaca T, tes Azis
    // 22 Des 2026: D tidak terbaca).
    if (batangTegak && idxL && !midL && idxCosL > 0.75 &&
        idxDy > -_abs(idxDx) * 0.16 && lengkungAwal > 0.8 &&
        _dist(lain[_Lm.INDEX_TIP], bTip) / maxPalm < 0.85) {
      return 'T';
    }
    final bentukLengkung = idxL && rngCosL < 0.5 &&
        (midCosL < 0.5 || lengkungAwal < 0.62) &&
        _abs(idxDx) > _abs(idxDy) * 0.8 &&
        keBatang(lain[_Lm.INDEX_TIP]) < 1.15 &&
        keBatang(lain[_Lm.THUMB_TIP]) < 1.15 &&
        lain[_Lm.THUMB_TIP].y > lain[_Lm.INDEX_TIP].y + maxPalm * 0.1;
    if (bentukLengkung) {
      if (lengkungAwal < 0.62 &&
          lain[_Lm.INDEX_TIP].y <= bTip.y + maxPalm * 0.45) {
        return 'P';
      }
      if (!batangTegak) return 'Q';
      if (lain[_Lm.THUMB_TIP].y > bTip.y + maxPalm * 0.2) {
        return 'D';
      }
      return 'P';
    }
    // B (Kamus: batang telunjuk tegak + TIGA jari tangan lain
    // lurus penuh mendatar rapat menyentuh batang, kelingking
    // terlipat, ibu jari jauh dari ujung telunjuk). Syarat lurus
    // diperketat dari terbuka longgar: jari D/P/Q yang terlipat
    // tidak boleh lagi terhitung tiga jari B.
    if (batangTegak && idxL && midL && rngL &&
        idxCosL > 0.72 && midCosL > 0.72 && rngCosL > 0.72 &&
        idxMendatar && midMendatar && rngMendatar &&
        lengkungAwal > 0.62 &&
        keBatang(lain[_Lm.INDEX_TIP]) < 0.75 &&
        keBatang(lain[_Lm.MIDDLE_TIP]) < 0.75 &&
        keBatang(lain[_Lm.RING_TIP]) < 0.85) {
      return 'B';
    }
    // T (Kamus: batang telunjuk tegak + telunjuk tangan lain
    // mendatar menyentuh UJUNG batang). Aturan H lama di sini
    // menangkap T (telunjuk mendatar + ibu jari berdekatan);
    // H Kamus kedua telunjuk tegak dan ibu jari bertemu, di
    // bagian akhir fungsi ini.
    final batangKuat =
        _abs(bTip.y - bBase.y) > _abs(bTip.x - bBase.x) * 1.4;
    if (idxL && !midL && batangKuat &&
        _dist(lain[_Lm.THUMB_TIP], lain[_Lm.INDEX_TIP]) / lainPalm > 0.8 &&
        idxDy > -_abs(idxDx) * 0.16 &&
        _abs(idxDy) < _abs(idxDx) * 0.38 &&
        _fingerStraightness(lain, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) > 0.75 &&
        _dist(lain[_Lm.INDEX_TIP], bTip) / maxPalm < 0.85) {
      return 'T';
    }
    // Y (Kamus: tangan atas bentuk L ibu jari+telunjuk menganga,
    // batang telunjuk tangan bawah menyentuh pergelangan/
    // pangkal tangan atas). Bentuk L ini tertangkap K karena
    // ibu jari+telunjuk dihitung dua jari menurun (tes Azis
    // 22 Des 2026: saat Y malah K muncul). Y wajib ibu jari
    // menganga dan jari tengah terlipat; K wajib tengah terbuka.
    final ibuMenganga = _isThumbOut(lain, lainPalm) &&
        _dist(lain[_Lm.THUMB_TIP], lain[_Lm.INDEX_TIP]) / lainPalm > 0.85;
    final tengahRapatTegak = midL &&
        lain[_Lm.MIDDLE_TIP].y < lain[_Lm.MIDDLE_MCP].y &&
        _dist(lain[_Lm.INDEX_TIP], lain[_Lm.MIDDLE_TIP]) / lainPalm < 0.85;
    if (idxL && ibuMenganga &&
        _abs(idxDx) > _abs(idxDy) * 0.3 &&
        (!midL &&
                terlipat(_Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) ||
            tengahRapatTegak) &&
        _dist(bTip, lain[_Lm.WRIST]) / maxPalm < 1.25) {
      return 'Y';
    }
    // F: telunjuk+tengah tangan lain MENDATAR menyentuh batang,
    // manis dan kelingking terlipat (tiga jari mendatar = B).
    if (batangTegak && idxL && midL && !rngL && idxMendatar && midMendatar &&
        _fingerStraightness(lain, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) > 0.6 &&
        _fingerStraightness(lain, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) > 0.6 &&
        _dist(lain[_Lm.INDEX_TIP], lain[_Lm.MIDDLE_TIP]) / lainPalm > 0.35 &&
        keBatang(lain[_Lm.INDEX_TIP]) < 1.3) {
      return 'F';
    }
    // K: telunjuk+tengah tangan lain MENURUN miring di sisi
    // batang, ujungnya dekat batang bagian atas, manis terlipat.
    // Ambang menurun lama (dy > 0,8|dx|) menolak K miring asli.
    final midTipMenurun = lain[_Lm.MIDDLE_TIP].y >
        lain[_Lm.MIDDLE_MCP].y + lainPalm * 0.15;
    if (batangTegak && idxL && !rngL && idxMenurun && (midL && midMenurun || midTipMenurun) &&
        keBatang(lain[_Lm.INDEX_TIP]) < 1.2 &&
        keBatang(lain[_Lm.MIDDLE_TIP]) < 1.6) {
      return 'K';
    }
    // D dan P sama-sama lengkung ibu jari-telunjuk tangan lain
    // di batang; bedanya letak lengkungnya. P: lengkung di ATAS
    // ujung batang. D: lengkung di SAMPING batang, ujung
    // telunjuk dan ibu jari menyentuh batang di bawah ujungnya.
    // Aturan lama hanya mengenal P di sini dan D bergantung
    // tebakan satu tangan O/C/Q, jadi D/P tidak terbaca.
    final lengkung = _dist(lain[_Lm.THUMB_TIP], lain[_Lm.INDEX_TIP]) / lainPalm;
    final jariLainTerlipat =
        terlipat(_Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
            terlipat(_Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    // P: lengkung kecil di atas ujung batang, telunjuk
    // mendatar, ibu jari dekat ujung telunjuk.
    if (lengkung < 0.75 && batangKuat && idxMendatar &&
        (jariLainTerlipat ||
            _dist(lain[_Lm.INDEX_TIP], lain[_Lm.MIDDLE_TIP]) / lainPalm < 0.35) &&
        lain[_Lm.INDEX_TIP].y <= bTip.y + maxPalm * 0.4 &&
        _dist(lain[_Lm.INDEX_TIP], bTip) / maxPalm < 1.4) {
      return 'P';
    }
    // D: lengkung besar di samping batang, telunjuk diagonal
    // naik menyentuh ujung batang, ibu jari menyentuh batang
    // di bawahnya, celah ibu-telunjuk lebar.
    if (jariLainTerlipat && batangTegak &&
        _abs(idxDx) > _abs(idxDy) * 0.8 &&
        keBatang(lain[_Lm.INDEX_TIP]) < 1.05 &&
        keBatang(lain[_Lm.THUMB_TIP]) < 1.3 &&
        lain[_Lm.THUMB_TIP].y > bTip.y) {
      return 'D';
    }
    // S: tangan lain membentuk C mendatar celahnya lebar,
    // ujungnya bertemu batang. Celah sempit adalah D/P di atas.
    if (lengkung >= 0.8 && lengkung < 1.5 && !midL &&
        _abs(idxDy) < _abs(idxDx) * 0.6 &&
        _dist(lain[_Lm.THUMB_TIP], bTip) / maxPalm < 1.6) {
      return 'S';
    }
  }

  // 0A. HURUF W (2 Tangan): Kedua tangan membentuk huruf V berdampingan (VV = W)
  final aIsV = _isHandFormingV(handA);
  final bIsV = _isHandFormingV(handB);
  if (aIsV && bIsV) {
    return 'W';
  }
  // W Kamus: dua V berdampingan, ibu jari kedua tangan bertemu di
  // tengah. Satu V yang tidak lolos syarat ketat tidak boleh
  // jatuh jadi 2 (tes Azis: W sering menghasilkan 2).
  {
    bool duaJari(List<TitikTangan> h) =>
        _isFingerOpenRelaxed(h, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
        _isFingerOpenRelaxed(h, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
        _isFingerFoldedRelaxed(h, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
        _isFingerFoldedRelaxed(h, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    if (duaJari(handA) && duaJari(handB) &&
        _dist(handA[_Lm.THUMB_TIP], handB[_Lm.THUMB_TIP]) / maxPalm < 1.6) {
      return 'W';
    }
  }

  // 0B. HURUF K & Y (2 Tangan): Satu tangan membentuk V / 2 jari + satu tangan meluruskan 1 telunjuk
  final aSingleIdx = _isHandSingleIndex(handA);
  final bSingleIdx = _isHandSingleIndex(handB);
  final aTwoFingers = aIsV || _isHandTwoFingers(handA);
  final bTwoFingers = bIsV || _isHandTwoFingers(handB);
  if ((aTwoFingers && bSingleIdx) || (bTwoFingers && aSingleIdx)) {
    final vHand = aTwoFingers ? handA : handB;
    final stemHand = aTwoFingers ? handB : handA;
    final stemBase = stemHand[_Lm.INDEX_MCP];
    final stemTip = stemHand[_Lm.INDEX_TIP];
    final svx = stemTip.x - stemBase.x;
    final svy = stemTip.y - stemBase.y;
    final stemVertical = _abs(svy) > _abs(svx) * 1.05 && svy < 0;

    final vCenter = TitikTangan((vHand[_Lm.INDEX_MCP].x + vHand[_Lm.MIDDLE_MCP].x) / 2, (vHand[_Lm.INDEX_MCP].y + vHand[_Lm.MIDDLE_MCP].y) / 2);
    final vTopY = math.min(vHand[_Lm.INDEX_TIP].y, vHand[_Lm.MIDDLE_TIP].y);

    // HURUF K cadangan: dua jari tangan lain benar-benar
    // MENURUN menyentuh sisi batang. Tanpa syarat menurun,
    // bentuk Y (L di atas batang) tertangkap K di sini.
    final vMenurun =
        vHand[_Lm.INDEX_TIP].y > vHand[_Lm.INDEX_MCP].y &&
            vHand[_Lm.MIDDLE_TIP].y > vHand[_Lm.MIDDLE_MCP].y;
    if (stemVertical && vMenurun &&
        stemTip.y < vCenter.y + 0.05 * maxPalm) {
      final idxTouch = _pointToSegment(vHand[_Lm.INDEX_TIP], stemBase, stemTip).dist / maxPalm;
      final midTouch = _pointToSegment(vHand[_Lm.MIDDLE_TIP], stemBase, stemTip).dist / maxPalm;
      final sideOffset = _abs(vHand[_Lm.MIDDLE_MCP].x - stemBase.x) / maxPalm;
      if (math.min(idxTouch, midTouch) < 1.2 && sideOffset > 0.25) {
        return 'K';
      }
    }

    // HURUF Y cadangan: tangan atas menganga di atas ujung
    // batang yang menyentuh pangkalnya.
    final vJariTegak =
        vHand[_Lm.INDEX_TIP].y < vHand[_Lm.INDEX_MCP].y - avgPalm * 0.3 &&
            vHand[_Lm.MIDDLE_TIP].y < vHand[_Lm.MIDDLE_MCP].y - avgPalm * 0.3;
    if ((aIsV || bIsV) && vJariTegak) {
      final nearBase = _dist(stemTip, vCenter) / avgPalm < 1.7;
      if (nearBase && stemTip.y > vTopY + 0.08 * avgPalm) {
        return 'Y';
      }
    }
  }

  // 0B2. HURUF B (2 Tangan): Satu telunjuk tegak vertikal (|) + 3 jari tangan lain menyentuh di sampingnya
  final aThree = _isHandThreeFingers(handA);
  final bThree = _isHandThreeFingers(handB);
  if ((aSingleIdx && bThree) || (bSingleIdx && aThree)) {
    final stemHand = aSingleIdx ? handA : handB;
    final threeHand = aSingleIdx ? handB : handA;
    final stemBase = stemHand[_Lm.INDEX_MCP];
    final stemTip = stemHand[_Lm.INDEX_TIP];
    final svx = stemTip.x - stemBase.x;
    final svy = stemTip.y - stemBase.y;
    final stemVertical = _abs(svy) > _abs(svx) * 1.05 && svy < 0;
    if (stemVertical) {
      final dIdx = _pointToSegment(threeHand[_Lm.INDEX_TIP], stemBase, stemTip).dist / maxPalm;
      final dMid = _pointToSegment(threeHand[_Lm.MIDDLE_TIP], stemBase, stemTip).dist / maxPalm;
      final dRng = _pointToSegment(threeHand[_Lm.RING_TIP], stemBase, stemTip).dist / maxPalm;
      // Cadangan B sama ketatnya: tiga jari lurus penuh mendatar
      // menyentuh batang, bukan jari lengkung D/P/Q yang longgar.
      bool lurusMendatar(int m, int pp, int t) =>
          _fingerStraightness(threeHand, m, pp, t) > 0.72 &&
          _abs(threeHand[t].x - threeHand[m].x) >
              _abs(threeHand[t].y - threeHand[m].y) * 1.1;
      final palmThree =
          _dist(threeHand[_Lm.WRIST], threeHand[_Lm.MIDDLE_MCP]);
      if (lurusMendatar(_Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
          lurusMendatar(_Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
          lurusMendatar(_Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
          palmThree > 0.01 &&
          _dist(threeHand[_Lm.THUMB_TIP], threeHand[_Lm.INDEX_TIP]) /
                  palmThree >
              0.62 &&
          dIdx < 0.75 && dMid < 0.75 && dRng < 0.85) {
        return 'B';
      }
    }
  }

  // 0C. HURUF D, P & Q (2 Tangan): Satu telunjuk (|) + tangan lainnya membentuk C (D) atau O (P jika vertikal, Q jika miring/ekor)
  if ((aSingleIdx && !bSingleIdx) || (bSingleIdx && !aSingleIdx)) {
    final stemHand = aSingleIdx ? handA : handB;
    final curveHand = aSingleIdx ? handB : handA;
    final stemBase = stemHand[_Lm.INDEX_MCP];
    final stemTip = stemHand[_Lm.INDEX_TIP];
    final svx = stemTip.x - stemBase.x;
    final svy = stemTip.y - stemBase.y;
    final stemVertical = _abs(svy) > _abs(svx) * 1.1 && svy < 0;

    final curvePred = _hurufSatuTangan(curveHand);
    if (curvePred == 'O' || curvePred == 'C' || curvePred == 'Q') {
      final idxNear = _pointToSegment(curveHand[_Lm.INDEX_TIP], stemBase, stemTip).dist / avgPalm;
      final thumbNear = _pointToSegment(curveHand[_Lm.THUMB_TIP], stemBase, stemTip).dist / avgPalm;
      if (math.min(idxNear, thumbNear) < 1.3 && svy < 0) {
        // Lengkung di atas ujung batang tegak = P, di samping
        // batang tegak = D, batang miring diagonal menyentuh
        // lengkung = Q (video Kamus Q dua tangan, ekor miring).
        if (!stemVertical) return 'Q';
        return curveHand[_Lm.INDEX_TIP].y <= stemTip.y + maxPalm * 0.35
            ? 'P'
            : 'D';
      }
    }
  }

  // 0D. HURUF S (2 Tangan): Kedua tangan membentuk C saling berhadapan/berkaitan
  if (!aSingleIdx && !bSingleIdx) {
    final predA = _hurufSatuTangan(handA);
    final predB = _hurufSatuTangan(handB);
    if (predA == 'C' && predB == 'C') {
      final cDist = math.min(
        _dist(handA[_Lm.INDEX_TIP], handB[_Lm.INDEX_TIP]),
        math.min(
          _dist(handA[_Lm.INDEX_TIP], handB[_Lm.THUMB_TIP]),
          _dist(handA[_Lm.THUMB_TIP], handB[_Lm.INDEX_TIP]),
        ),
      );
      if (cDist / maxPalm < 1.35) {
        return 'S';
      }
    }
  }

  final indexStraightA = _isFingerStraight(
    handA,
    _Lm.INDEX_MCP,
    _Lm.INDEX_PIP,
    _Lm.INDEX_TIP,
    0.45
  );
  final indexStraightB = _isFingerStraight(
    handB,
    _Lm.INDEX_MCP,
    _Lm.INDEX_PIP,
    _Lm.INDEX_TIP,
    0.45
  );
  if (!indexStraightA || !indexStraightB) return null;

  // Pastikan jari manis & kelingking tidak ikut berdiri (bukan telapak terbuka)
  final ringStraightA = _isFingerStraight(handA, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.72);
  final pinkyStraightA = _isFingerStraight(handA, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.72);
  final ringStraightB = _isFingerStraight(handB, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.72);
  final pinkyStraightB = _isFingerStraight(handB, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.72);
  final jariLainIkutLurus =
      ringStraightA || pinkyStraightA || ringStraightB || pinkyStraightB;

  final aBase = handA[_Lm.INDEX_MCP];
  final aPip = handA[_Lm.INDEX_PIP];
  final aTip = handA[_Lm.INDEX_TIP];
  final bBase = handB[_Lm.INDEX_MCP];
  final bPip = handB[_Lm.INDEX_PIP];
  final bTip = handB[_Lm.INDEX_TIP];

  final vAx = aTip.x - aBase.x;
  final vAy = aTip.y - aBase.y;
  final vBx = bTip.x - bBase.x;
  final vBy = bTip.y - bBase.y;
  final lenA = _hypot(vAx, vAy);
  final lenB = _hypot(vBx, vBy);
  if (lenA < 1e-4 || lenB < 1e-4) return null;

  final absCos = _abs((vAx * vBx + vAy * vBy) / (lenA * lenB));
  final tipDist = _dist(aTip, bTip) / avgPalm;
  final baseDist = _dist(aBase, bBase) / avgPalm;

  // 1. HURUF T: Satu telunjuk vertikal, satu telunjuk horizontal menyentuh ujung/bagian atasnya
  final aIsVertical = _abs(vAy) > _abs(vAx) * 1.35 && vAy < 0;
  final bIsVertical = _abs(vBy) > _abs(vBx) * 1.35 && vBy < 0;
  final aIsHorizontal = _abs(vAx) > _abs(vAy) * 1.35;
  final bIsHorizontal = _abs(vBx) > _abs(vBy) * 1.35;

  if ((aIsVertical && bIsHorizontal) || (bIsVertical && aIsHorizontal)) {
    final vTip = aIsVertical ? aTip : bTip;
    final hBase = aIsVertical ? bBase : aBase;
    final hTip = aIsVertical ? bTip : aTip;
    final touchDist = _pointToSegment(vTip, hBase, hTip).dist;
    final hHand = aIsVertical ? handB : handA;
    final tengahIkutMendatar =
        _fingerStraightness(hHand, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) > 0.6 &&
            _abs(hHand[_Lm.MIDDLE_TIP].y - hHand[_Lm.MIDDLE_MCP].y) <
                _abs(hHand[_Lm.MIDDLE_TIP].x - hHand[_Lm.MIDDLE_MCP].x);
    if (touchDist / avgPalm < 0.8 && absCos < 0.5 && !tengahIkutMendatar) {
      return 'T';
    }
  }

  if (jariLainIkutLurus) return null;

  // 1B. HURUF H (2 Tangan): Kedua telunjuk berdiri sejajar vertikal (| |) & kedua ibu jari bertemu di tengah (|-|)
  if (aIsVertical && bIsVertical && absCos > 0.78 && tipDist > 0.65 && baseDist > 0.65) {
    final thumbsDist = _dist(handA[_Lm.THUMB_TIP], handB[_Lm.THUMB_TIP]) / avgPalm;
    if (thumbsDist < 0.75) {
      return 'H';
    }
  }

  // Urutkan tangan kiri vs kanan berdasarkan posisi pangkal telunjuk (INDEX_MCP.x)
  final leftIsA = aBase.x <= bBase.x;
  final leftTip = leftIsA ? aTip : bTip;
  final rightTip = leftIsA ? bTip : aTip;
  final leftPip = leftIsA ? aPip : bPip;
  final rightPip = leftIsA ? bPip : aPip;

  // 2. HURUF X (dicek SEBELUM A agar jari yang menyilang tidak salah terbaca sebagai A):
  //    a) Kedua segmen telunjuk berpotongan di bagian tengah (bukan hanya di ujung), ATAU
  //    b) Ujung telunjuk kiri sudah melewati ke kanan ujung telunjuk kanan (menyilang jelas)
  final inter = _segmentIntersectionParams(aBase, aTip, bBase, bTip);
  final segmentsCrossInMiddle =
    !inter.parallel &&
    inter.t >= 0.05 &&
    inter.t <= 0.88 &&
    inter.u >= 0.05 &&
    inter.u <= 0.88 &&
    tipDist > 0.22 &&
    absCos < 0.88;

  final tipsCrossedOver =
    leftTip.x > rightTip.x + 0.06 * avgPalm &&
    _dist(leftPip, rightPip) / avgPalm < 0.95 &&
    absCos < 0.88;

  if (segmentsCrossInMiddle || tipsCrossedOver) {
    return 'X';
  }

  // 3. HURUF A: Kedua ujung telunjuk bertemu di puncak segitiga (/\) TANPA saling menyilang
  final bothPointingUp = vAy < -lenA * 0.25 && vBy < -lenB * 0.25;
  final notCrossed = leftTip.x <= rightTip.x + 0.1 * avgPalm;
  if (bothPointingUp && notCrossed && tipDist < 0.58 && baseDist > tipDist + 0.3 && absCos < 0.92) {
    return 'A';
  }

  return null;
}

/**
 * Klasifikasi terpadu untuk 1 atau 2 tangan.
 * Prioritaskan gestur 2-tangan (A, T, X) jika 2 tangan terdeteksi,
 * lalu fallback ke gestur 1-tangan (C, I, L, O, U, V).
 */
String? klasifikasiHurufBisindo(List<List<TitikTangan>> hands) {
  if (hands.isEmpty) return null;

  if (hands.length >= 2) {
    final twoHandPred = _hurufDuaTangan(hands[0], hands[1]);
    if (twoHandPred != null) return twoHandPred;
  }

  for (final hand in hands) {
    final singlePred = _hurufSatuTangan(hand);
    if (singlePred != null) return singlePred;
  }

  return null;
}

const List<List<int>> koneksiTangan = [
  [0, 1], [1, 2], [2, 3], [3, 4],
  [0, 5], [5, 6], [6, 7], [7, 8],
  [5, 9], [9, 10], [10, 11], [11, 12],
  [9, 13], [13, 14], [14, 15], [15, 16],
  [13, 17], [17, 18], [18, 19], [19, 20],
  [0, 17],
];

/// Ibu jari benar-benar terbuka menjauh, bukan sekadar menyentuh ujung
/// jari lain. Pada bentuk angka 0 ibu jari bertemu ujung jari yang
/// melingkar; ibu jari seperti itu TIDAK boleh terhitung jari tegak
/// (itulah sebab 0 terbaca 1 pada laporan Azis 19 Des 2026).
bool _ibuJariTerbuka(List<TitikTangan> lm, double palm) {
  if (!_isThumbOut(lm, palm)) return false;
  final thumbTip = lm[_Lm.THUMB_TIP];
  final jauhDariUjungJari =
      _dist(thumbTip, lm[_Lm.INDEX_TIP]) / palm > 0.55 &&
      _dist(thumbTip, lm[_Lm.MIDDLE_TIP]) / palm > 0.55;
  return jauhDariUjungJari;
}

/// Bentuk angka 0: ujung jari berkumpul melingkar bertemu ibu jari.
/// Dibedakan dari huruf O: pada O hanya telunjuk yang bertemu ibu
/// jari, ujung jari tengah/manis masih jauh; pada 0 ujung telunjuk,
/// tengah, dan manis sama-sama berkumpul dekat ibu jari.
bool _bentukNol(List<TitikTangan> lm) {
  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  if (palm < 0.01) return false;
  final thumbTip = lm[_Lm.THUMB_TIP];
  final keTelunjuk = _dist(thumbTip, lm[_Lm.INDEX_TIP]) / palm;
  final keTengah = _dist(thumbTip, lm[_Lm.MIDDLE_TIP]) / palm;
  final keManis = _dist(thumbTip, lm[_Lm.RING_TIP]) / palm;
  final keKelingking = _dist(thumbTip, lm[_Lm.PINKY_TIP]) / palm;
  final tidakAdaJariTegak =
      !_isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
      !_isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
      !_isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
      !_isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
  // O Kamus: jari memanjang menyamping melengkung membentuk
  // lingkaran, ujungnya berkumpul dekat ibu jari seperti 0.
  // Angka 0: ujung jari mencubit ibu jari dengan jari terlipat
  // ke bawah. Jari memanjang menyamping bukan 0.
  final jariMemanjangMenyamping =
      _dist(lm[_Lm.WRIST], lm[_Lm.INDEX_TIP]) / palm > 1.25 &&
          _abs(lm[_Lm.INDEX_TIP].x - lm[_Lm.INDEX_MCP].x) >
              _abs(lm[_Lm.INDEX_TIP].y - lm[_Lm.INDEX_MCP].y);
  if (jariMemanjangMenyamping) return false;
  // Telunjuk tegak ke atas dengan ibu jari dekat ujungnya
  // adalah R/U, bukan cubitan 0.
  if (lm[_Lm.INDEX_TIP].y < lm[_Lm.INDEX_MCP].y - palm * 0.25) {
    return false;
  }
  return tidakAdaJariTegak &&
      keTelunjuk < 0.5 &&
      keTengah < 0.45 &&
      keManis < 0.35 &&
      keKelingking < 0.5;
}

/// Hitung jari tegak satu tangan (4 jari + ibu jari terbuka menjauh).
int _hitungJariTegak(List<TitikTangan> lm) {
  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  var n = 0;
  if (_isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP)) n++;
  if (_isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP)) n++;
  if (_isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP)) n++;
  if (_isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP)) n++;
  if (palm > 0.01 && _ibuJariTerbuka(lm, palm)) n++;
  return n;
}

/// Hitung jari terbuka longgar (toleransi perspektif) + ibu jari
/// terbuka, khusus angka dua tangan 6-9.
int _hitungJariLonggar(List<TitikTangan> lm) {
  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  var n = 0;
  if (_isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP)) n++;
  if (_isFingerOpenRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP)) n++;
  if (_isFingerOpenRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP)) n++;
  if (_isFingerOpenRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP)) n++;
  if (palm > 0.01 && _ibuJariTerbuka(lm, palm)) n++;
  return n;
}

/// Angka 0-9 dari hitung jari. Aturan baru (Tutur Tangan tidak punya
/// aturan angka): satu tangan 0-5 (0 = ujung jari melingkar bertemu
/// ibu jari, atau kepalan), dua tangan 6-9 (5 + 1..4). Ini BUKAN
/// bentuk resmi angka BISINDO 6-10 yang bentuknya khusus; perlu
/// validasi guru Tuli/GERKATIN.
String? klasifikasiAngka(List<List<TitikTangan>> hands) {
  final valid = hands.where((h) => h.length >= 21).toList();
  if (valid.isEmpty) return null;
  if (valid.length == 1 && _bentukNol(valid[0])) return '0';
  if (valid.length >= 2) {
    // 6-9 = telapak terbuka (5) + 1..4 jari tangan lain. Ibu jari
    // tangan digit TIDAK dihitung dan kelingking tangan digit
    // harus benar-benar lurus: hitung longgar sebelumnya kelebihan
    // satu sehingga 8 terbaca 9 (tes Azis 21 Des 2026) — ibu jari
    // tangan digit yang menyamping ikut terhitung dan kelingking
    // terlipat lolos ambang longgar cos>0,12.
    for (var i = 0; i < 2; i++) {
      final dasar = valid[i];
      final digit = valid[1 - i];
      if (_hitungJariLonggar(dasar) >= 5) {
        // Jempol tangan digit DIHITUNG (Kamus angka 6 = telapak
        // terbuka + jempol tangan lain tegak; tes Azis 21 Des
        // 2026: 5+jempol dan 5+telunjuk sama-sama terbaca 6,
        // padahal jempol+telunjuk harus 7, +tengah 8, +manis 9).
        // Urutan hitung: jempol, telunjuk, tengah, manis.
        // Kelingking hanya dihitung bila jempol terlipat
        // (5+4 jari = 9), supaya tidak kelebihan jadi 10.
        final palmDigit = _dist(digit[_Lm.WRIST], digit[_Lm.MIDDLE_MCP]);
        final jempol = palmDigit > 0.01 && _ibuJariTerbuka(digit, palmDigit);
        var n = jempol ? 1 : 0;
        if (_isFingerOpenRelaxed(digit, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP)) n++;
        if (_isFingerOpenRelaxed(digit, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP)) n++;
        if (_isFingerOpenRelaxed(digit, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP)) n++;
        if (!jempol &&
            _isFingerStraight(digit, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.5)) {
          n++;
        }
        if (n >= 1 && n <= 4) return '${5 + n}';
      }
    }
    final total = _hitungJariLonggar(valid[0]) + _hitungJariLonggar(valid[1]);
    if (total >= 6 && total <= 9) return '$total';
    if (total == 10) return null; // 10 di luar 0-9
    return '$total';
  }
  return '${_hitungJariTegak(valid[0])}';
}

/// Klasifikasi SATU mode: huruf A-Z dan angka 0-9 dibaca sekaligus
/// dari kamera yang sama (keputusan Azis 19 Des 2026, tanpa pemilih
/// mode). Bentuk yang sama persis untuk huruf dan angka dipilih satu
/// secara konsisten:
/// - J/Z bergerak dan huruf dua tangan didahulukan (di view model
///   J/Z dicek sebelum fungsi ini; di sini huruf dua tangan sebelum
///   angka 6-9, jadi W tidak terbaca 4; M/N hanya bila jari tangan atas
///   menempel telapak mengarah turun/mendatar, jari tegak
///   di samping telapak terbuka adalah angka 8/9).
/// - F (lingkaran + 3 jari), L (telunjuk + ibu jari), R (menyilang),
///   I (kelingking), C melengkung: huruf, karena bentuknya khas.
/// - Telunjuk saja tegak = 1; telunjuk+tengah rapat dengan ibu
///   jari menahan jari terlipat = 2, rapat tegak ibu jari di
///   telapak = U, menganga = V, menyilang = R.
/// - Telunjuk+tengah+manis tanpa ibu jari = E; dengan ibu jari
///   terbuka = 4. Angka 3 = ibu jari+telunjuk+tengah.
/// - Empat jari tanpa ibu jari = 4, telapak terbuka penuh = 5.
/// - Ujung jari berkumpul melingkar ke ibu jari = 0; hanya telunjuk
///   bertemu ibu jari = O. Kepalan tanpa jari tegak = 0.
/// Bentuk angka 1: telunjuk tegak sendirian, jari lain terlipat,
/// ibu jari menahan jari terlipat. Syarat lama (telunjuk lurus
/// penuh kosinus > 0,72 dan ibu jari tidak terbuka menjauh)
/// menolak 1 di tangan Azis (22 Des 2026) dan model angka v2
/// memang lemah di 1, jadi tampil kosong. Pembeda dari media
/// Kamus: 1 ibu jarinya menahan ujung jari terlipat (jarak ibu
/// ke ujung manis/kelingking 0,42-0,46 palm); L ibu jarinya
/// menganga jauh dari ujung terlipat (> 0,85) dan jauh dari
/// ujung telunjuk; U Kamus ibu jarinya ikut tegak di samping
/// telunjuk; I kelingking yang tegak, bukan telunjuk.
bool _bentukSatu(List<TitikTangan> lm, double palm) {
  if (!_isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP)) {
    return false;
  }
  if (lm[_Lm.INDEX_TIP].y > lm[_Lm.INDEX_MCP].y - palm * 0.35) return false;
  if (!_isFingerFoldedRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) ||
      !_isFingerFoldedRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) ||
      !_isFingerFoldedRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP)) {
    return false;
  }
  // Ujung telunjuk harus yang paling atas (I kelingkingnya).
  if (lm[_Lm.INDEX_TIP].y > lm[_Lm.PINKY_TIP].y + palm * 0.2) return false;
  // Telunjuk melengkung adalah C, bukan 1.
  if (_fingerStraightness(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) <
      0.35) {
    return false;
  }
  final ibuDx = lm[_Lm.THUMB_TIP].x - lm[_Lm.THUMB_MCP].x;
  final ibuDy = lm[_Lm.THUMB_TIP].y - lm[_Lm.THUMB_MCP].y;
  final ibuTegak = ibuDy < -palm * 0.28 &&
      -ibuDy > _abs(ibuDx) * 1.1 &&
      lm[_Lm.THUMB_TIP].y < lm[_Lm.INDEX_MCP].y + palm * 0.1;
  if (ibuTegak) return false; // U Kamus
  final ibuKeUjungTelunjuk = _dist(lm[_Lm.THUMB_TIP], lm[_Lm.INDEX_TIP]) / palm;
  final ibuKeUjungTerlipat = math.min(
        _dist(lm[_Lm.THUMB_TIP], lm[_Lm.RING_TIP]),
        _dist(lm[_Lm.THUMB_TIP], lm[_Lm.PINKY_TIP]),
      ) /
      palm;
  if (ibuKeUjungTelunjuk > 0.9 && ibuKeUjungTerlipat > 0.85) {
    return false; // L ibu jari menganga
  }
  // U menempel: ujung tengah tinggi di sepanjang telunjuk dan
  // ibu jari dekat ujung telunjuk. Pada 1 ujung tengah terlipat
  // rendah di telapak, jadi tidak tertangkap syarat ini.
  final tengahDiSepanjang = _pointToSegment(
          lm[_Lm.MIDDLE_TIP], lm[_Lm.INDEX_MCP], lm[_Lm.INDEX_TIP])
      .dist /
      palm;
  if (tengahDiSepanjang < 0.45 &&
      lm[_Lm.MIDDLE_TIP].y < lm[_Lm.INDEX_PIP].y &&
      ibuKeUjungTelunjuk < 0.6) {
    return false;
  }
  return true;
}

String? klasifikasiTerpadu(List<List<TitikTangan>> hands) {
  final valid = hands.where((h) => h.length >= 21).toList();
  if (valid.isEmpty) return null;

  if (valid.length >= 2) {
    final hurufDua = _hurufDuaTangan(valid[0], valid[1]);
    if (hurufDua != null) return hurufDua;
    // Angka dua tangan hanya 6-9 yang didahulukan. Urutan lama
    // mengembalikan hitung jari berapa pun sebelum huruf satu
    // tangan, jadi huruf satu tangan (R, Q lingkaran, I, L)
    // yang ditunjukkan sementara tangan lain ikut terlihat di
    // bingkai selalu kalah jadi angka 4/5/6 dan tidak pernah
    // terbaca (video Kamus R terbaca 4/6, Q terbaca 5/6; tes
    // Azis 22 Des 2026: R dan Q tidak terbaca).
    final angka = klasifikasiAngka(valid);
    String? hurufSatu;
    String? angkaSatu;
    for (final hand in valid) {
      final satu = klasifikasiTerpadu([hand]);
      if (satu == null) continue;
      // Huruf didahulukan dari angka satu tangan: tangan
      // istirahat yang terbuka terbaca 5 dan tidak boleh
      // menutupi huruf di tangan satunya.
      if (satu.codeUnitAt(0) < 48 || satu.codeUnitAt(0) > 57) {
        // R menyilang dan Q lingkaran bentuknya khas dan tidak
        // pernah jadi tangan digit angka 6-9, jadi keduanya
        // mendahului angka dua tangan juga: telapak istirahat
        // terbuka (5) + telunjuk R terhitung 6 oleh hitung jari.
        if (satu == 'R' || satu == 'Q') return satu;
        hurufSatu ??= satu;
      } else {
        angkaSatu ??= satu;
      }
    }
    if (angka != null &&
        angka.length == 1 &&
        angka.codeUnitAt(0) >= 54 &&
        angka.codeUnitAt(0) <= 57) {
      return angka;
    }
    return hurufSatu ?? angkaSatu ?? angka;
  }

  final lm = valid[0];
  if (_bentukNol(lm)) return '0';

  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  if (palm < 0.01) return null;
  final ibuTerbuka = _ibuJariTerbuka(lm, palm);
  final telunjuk =
      _isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP, 0.72);
  final tengah =
      _isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.68);
  final manis =
      _isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.68);
  final kelingking =
      _isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.65);

  // Tiga jari tegak/miring = angka 3; tiga jari mendatar = E
  // (di _hurufSatuTangan). Zona miring dipilih 3 secara konsisten.
  if (telunjuk && tengah && manis && !kelingking && _jariTegak(lm)) return '3';
  // Pola angka yang khas, dicek sebelum huruf supaya tidak tertukar:
  // 3 = ibu jari + telunjuk + tengah; 4 = ibu jari + 3 jari pertama.
  // Ibu jari angka 3 berdiri di samping telunjuk dan ujungnya dekat
  // jari lain, jadi syarat "jauh dari ujung jari" dilonggarkan di
  // sini: cukup ibu jari terbuka dan ujungnya setinggi pangkal
  // telunjuk.
  final ibuBerdiri = _isThumbOut(lm, palm) &&
      lm[_Lm.THUMB_TIP].y < lm[_Lm.INDEX_MCP].y + palm * 0.2;
  if ((ibuTerbuka || ibuBerdiri) && telunjuk && tengah && !manis && !kelingking) return '3';
  if ((ibuTerbuka || ibuBerdiri) && telunjuk && tengah && manis && !kelingking && !_jariMendatar(lm)) return '4';
  // 5 = telapak terbuka penuh; 4 = empat jari tanpa ibu jari.
  if (telunjuk && tengah && manis && kelingking) {
    return ibuTerbuka ? '5' : '4';
  }
  // 1 = telunjuk tegak sendirian, ibu jari menahan jari
  // terlipat (I kelingking, L ibu menganga, U ibu ikut tegak).
  if (_bentukSatu(lm, palm)) {
    final huruf = _hurufSatuTangan(lm);
    if (huruf == 'C' || huruf == 'U' || huruf == 'L') return huruf;
    return '1';
  }

  final huruf = _hurufSatuTangan(lm);
  if (huruf != null) return huruf;

  // Ibu jari saja terbuka bukan angka 1 (1 = telunjuk tegak).
  if (ibuTerbuka && !telunjuk && !tengah && !manis && !kelingking) {
    return null;
  }
  // Tidak ada bentuk huruf yang cocok: jatuh ke hitung jari
  // (termasuk kepalan = 0).
  return klasifikasiAngka(valid);
}

/// Angka satu tangan yang polanya jelas dan tidak menabrak huruf,
/// sebagai penyelamat bila model angka menolak (tes Azis 21 Des
/// 2026: 0, 2, 4, 5 tidak terbaca dan 1 susah, padahal 3 terbaca
/// dan 6-9 aturan terbaca — polanya persis ambang model: 1/3
/// ambang rendah, 0/2/4/5 ambang 0,5, dan angka aturan bentuk
/// disembunyikan selama model siap sehingga penolakan model
/// berarti kosong). Hanya pola ketat di sini yang boleh tampil
/// dari aturan; hitung jari umum tidak, supaya huruf tidak jadi
/// angka (V/U/R, L, F, O, C tetap huruf dari klasifikasiTerpadu).
String? angkaGeometriJelas(List<List<TitikTangan>> hands) {
  final valid = hands.where((h) => h.length >= 21).toList();
  if (valid.length != 1) return null;
  final lm = valid[0];
  if (_bentukNol(lm)) return '0';
  final palm = _dist(lm[_Lm.WRIST], lm[_Lm.MIDDLE_MCP]);
  if (palm < 0.01) return null;
  final ibuTerbuka = _ibuJariTerbuka(lm, palm);
  final telunjuk =
      _isFingerStraight(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP, 0.72);
  final tengah =
      _isFingerStraight(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.68);
  final manis =
      _isFingerStraight(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.68);
  final kelingking =
      _isFingerStraight(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.65);
  // 5 telapak penuh, 4 empat jari tanpa ibu jari (B BISINDO dua
  // tangan, jadi satu tangan empat jari tidak menabrak huruf).
  if (telunjuk && tengah && manis && kelingking) {
    return ibuTerbuka ? '5' : '4';
  }
  final ibuBerdiri = _isThumbOut(lm, palm) &&
      lm[_Lm.THUMB_TIP].y < lm[_Lm.INDEX_MCP].y + palm * 0.2;
  if ((ibuTerbuka || ibuBerdiri) &&
      telunjuk && tengah && manis && !kelingking && !_jariMendatar(lm)) {
    return '4';
  }
  // 2: telunjuk+tengah tegak renggang sedang, manis/kelingking
  // terlipat ditahan ibu jari, tidak menyilang (R). Syarat lama
  // (dua jari lurus penuh dan ibu jari < 0,55 palm dari pangkal
  // jari terlipat) menolak 2 Kamus sendiri (ibu ke pangkal
  // manis 0,57-0,68) dan 2 Azis, jadi penyelamat tidak pernah
  // tampil. V dijaga pembeda lipatan/pangkal manis; U rapat
  // sejajar tidak masuk.
  {
    final idxOpen =
        _isFingerOpenRelaxed(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midOpen =
        _isFingerOpenRelaxed(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngFold =
        _isFingerFoldedRelaxed(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final pnkFold =
        _isFingerFoldedRelaxed(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    final tegak = lm[_Lm.INDEX_TIP].y < lm[_Lm.INDEX_MCP].y &&
        lm[_Lm.MIDDLE_TIP].y < lm[_Lm.MIDDLE_MCP].y;
    final menyilang =
        (lm[_Lm.INDEX_MCP].x - lm[_Lm.MIDDLE_MCP].x) *
                (lm[_Lm.INDEX_TIP].x - lm[_Lm.MIDDLE_TIP].x) <
            0;
    final sudut = _sudutBukaan(lm);
    final indexToMiddle = _dist(lm[_Lm.INDEX_TIP], lm[_Lm.MIDDLE_TIP]) / palm;
    final ringCos = _fingerStraightness(
        lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final ibuKePangkalManis = _dist(lm[_Lm.THUMB_TIP], lm[_Lm.RING_MCP]) / palm;
    final ibuMenahan =
        _dist(lm[_Lm.THUMB_TIP], lm[_Lm.RING_TIP]) / palm < 0.65 ||
            _dist(lm[_Lm.THUMB_TIP], lm[_Lm.PINKY_TIP]) / palm < 0.65 ||
            ibuKePangkalManis < 0.75;
    if (idxOpen && midOpen && rngFold && pnkFold && tegak && !menyilang &&
        sudut >= 13 &&
        sudut < 34 &&
        indexToMiddle >= 0.42 &&
        ibuMenahan &&
        !(ibuKePangkalManis < 0.42 || ringCos < -0.4)) {
      return '2';
    }
  }
  // 1: bentuk yang sama dengan klasifikasiTerpadu.
  if (_bentukSatu(lm, palm)) return '1';
  return null;
}

/// Pelacak gerakan J (ayunan kelingking) dan Z (zig-zag telunjuk),
/// dipindah dari motionGestureTracker.ts Tutur Tangan (jendela 1650ms,
/// hasil ditahan 1850ms).
class PelacakGerakanJZ {
  final List<({double x, double y, int t})> _j = [];
  final List<({double x, double y, int t})> _z = [];
  String? _terkunci;
  int _terkunciSampai = 0;

  void reset() {
    _j.clear();
    _z.clear();
    _terkunci = null;
    _terkunciSampai = 0;
  }

  bool _jariPanjang(List<TitikTangan> lm, int mcp, int pip, int tip) {
    final w = lm[_Lm.WRIST];
    return _dist(w, lm[tip]) > _dist(w, lm[pip]) * 1.03 &&
        _dist(w, lm[tip]) > _dist(w, lm[mcp]) * 1.12;
  }

  bool _poseJ(List<TitikTangan> lm) =>
      _jariPanjang(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP) &&
      !_jariPanjang(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
      !_jariPanjang(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
      !_jariPanjang(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);

  bool _poseZ(List<TitikTangan> lm) {
    // Z Kamus: tangan RATA mendatar (semua jari rapat memanjang
    // menyamping) digerakkan zig-zag, bukan telunjuk saja.
    // Syarat lama telunjuk-saja menolak bentuk Kamus ini,
    // jadi lintasan Z tidak pernah terkumpul (tes Azis
    // 22 Des 2026: Z tidak terbaca).
    final telunjukSaja =
        _jariPanjang(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
            !_jariPanjang(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
            !_jariPanjang(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
            !_jariPanjang(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);
    // Tangan rata Kamus: jari rapat memanjang menyamping,
    // telapak menghadap bawah. Manis/kelingking kadang tampak
    // memendek, jadi cukup telunjuk+tengah panjang mendatar
    // dan satu jari lain ikut memanjang menyamping.
    final arah = _arahJari(lm);
    final menyamping = _abs(arah.dx) > _abs(arah.dy) * 0.9;
    final tanganRata = menyamping &&
        _jariPanjang(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
        _jariPanjang(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
        (_jariPanjang(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) ||
            _isFingerOpenRelaxed(
                lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP));
    return telunjukSaja || tanganRata;
  }

  void _dorong(List<({double x, double y, int t})> trail, double x, double y, int t) {
    if (trail.isNotEmpty) {
      final last = trail.last;
      if (_hypot(last.x - x, last.y - y) < 0.008 && t - last.t < 60) return;
    }
    trail.add((x: x, y: y, t: t));
    if (trail.length > 48) trail.removeAt(0);
  }

  String? update(List<List<TitikTangan>> hands, int nowMs) {
    if (_terkunci != null && nowMs < _terkunciSampai) return _terkunci;
    if (nowMs >= _terkunciSampai) _terkunci = null;
    final cutoff = nowMs - 2600;
    _j.removeWhere((p) => p.t < cutoff);
    _z.removeWhere((p) => p.t < cutoff);
    // Tangan lain yang ikut terlihat di bingkai tidak boleh
    // membatalkan pelacak: pilih tangan yang posenya J/Z.
    final valid = hands.where((h) => h.length >= 21).toList();
    if (valid.isEmpty) return null;
    var lm = valid[0];
    for (final h in valid) {
      if (_poseJ(h) || _poseZ(h)) {
        lm = h;
        break;
      }
    }
    if (_poseJ(lm)) {
      final pt = lm[_Lm.PINKY_TIP];
      _dorong(_j, pt.x, pt.y, nowMs);
      if (_deteksiJ(_j)) {
        _terkunci = 'J';
        _terkunciSampai = nowMs + 1850;
        return 'J';
      }
    } else if (_j.isNotEmpty && nowMs - _j.last.t > 1200) {
      _j.clear();
    }
    if (_poseZ(lm)) {
      final pt = lm[_Lm.MIDDLE_TIP];
      _dorong(_z, pt.x, pt.y, nowMs);
      if (_deteksiZ(_z)) {
        _terkunci = 'Z';
        _terkunciSampai = nowMs + 1850;
        return 'Z';
      }
    } else if (_z.isNotEmpty && nowMs - _z.last.t > 1200) {
      _z.clear();
    }
    return null;
  }

  bool _deteksiJ(List<({double x, double y, int t})> trail) {
    if (trail.length < 7) return false;
    final first = trail.first;
    final last = trail.last;
    var maxY = double.negativeInfinity;
    var maxYIdx = 0;
    var pathLen = 0.0;
    for (var i = 0; i < trail.length; i++) {
      if (trail[i].y > maxY) {
        maxY = trail[i].y;
        maxYIdx = i;
      }
      if (i > 0) pathLen += _hypot(trail[i - 1].x - trail[i].x, trail[i - 1].y - trail[i].y);
    }
    final dropY = maxY - first.y;
    final horizHook = _abs(last.x - first.x);
    final bottomCurve = _abs(last.x - trail[maxYIdx].x);
    final midPt = trail[math.max(1, (maxYIdx * 0.7).floor())];
    final firstHalfDrop = midPt.y - first.y;
    // Ambang diturunkan (tes Azis: J susah, pipa hilang di jalan
    // — kelingking melengkung di ujung kait memutus pose).
    return pathLen >= 0.14 &&
        dropY >= 0.07 &&
        firstHalfDrop >= 0.03 &&
        (horizHook >= 0.045 || bottomCurve >= 0.025) &&
        maxYIdx >= 2;
  }

  bool _deteksiZ(List<({double x, double y, int t})> trail) {
    if (trail.length < 5) return false;
    final step = math.max(1, trail.length ~/ 18);
    final pts = <({double x, double y, int t})>[];
    for (var i = 0; i < trail.length; i += step) {
      pts.add(trail[i]);
    }
    if (pts.last != trail.last) pts.add(trail.last);
    final n = pts.length;
    for (var i = 0; i < n - 3; i++) {
      for (var j = i + 1; j < n - 2; j++) {
        final dx1 = pts[j].x - pts[i].x;
        final dy1 = pts[j].y - pts[i].y;
        if (_abs(dx1) < 0.022 || _abs(dy1) > _abs(dx1) * 1.15) continue;
        for (var k = j + 1; k < n - 1; k++) {
          final dx2 = pts[k].x - pts[j].x;
          final dy2 = pts[k].y - pts[j].y;
          if (dy2 < 0.016 || dx1 * dx2 >= 0 || _abs(dx2) < 0.016) continue;
          for (var m = k + 1; m < n; m++) {
            final dx3 = pts[m].x - pts[k].x;
            final dy3 = pts[m].y - pts[k].y;
            if (dx1 * dx3 > 0 && _abs(dx3) >= 0.022 && _abs(dy3) <= _abs(dx3) * 1.15) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }
}
