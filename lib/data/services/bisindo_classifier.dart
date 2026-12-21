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
  if (
    !indexStraight &&
    _isFingerStraight(landmarks, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP, 0.82) &&
    _isFingerStraight(landmarks, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP, 0.82) &&
    _isFingerStraight(landmarks, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP, 0.8) &&
    thumbToIndex < 0.55 &&
    _jariTegak(landmarks)
  ) {
    return 'F';
  }
  // Q satu tangan (Kamus: lingkaran ibu jari-telunjuk, jari lain
  // melengkung di atas lingkaran, bukan tegak).
  if (!indexStraight && thumbToIndex < 0.55 && !_jariTegak(landmarks) &&
      !middleStraight && !ringStraight) {
    return 'Q';
  }

  // 0B. HURUF E: 3 jari lurus MENDATAR membentuk 3 garis E.
  // Tiga jari yang sama tapi TEGAK adalah angka 3, bukan E
  // (laporan Azis 21 Des 2026: 3 terbaca E karena arah jari
  // tidak pernah diperiksa).
  if (indexStraight && middleStraight && ringStraight && !pinkyStraight && _jariMendatar(landmarks)) {
    return 'E';
  }

  // 1. HURUF I: Hanya kelingking yang berdiri lurus, ibu jari terlipat (tidak terbuka lebar ke samping)
  if (pinkyStraight && !indexStraight && !middleStraight && !ringStraight && !thumbOut) {
    return 'I';
  }

  // 1B. HURUF L (toleransi chirality terbalik saat punggung tangan/cahaya redup: 1 jari tegak + ibu jari terbuka 90°)
  if (
    pinkyStraight &&
    !indexStraight &&
    !middleStraight &&
    !ringStraight &&
    thumbOut &&
    thumbToPinky > 1.0
  ) {
    return 'L';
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
    if (idxOpen && midOpen && rngFold && pnkFold &&
        mcpDx * tipDx < 0 && _sudutBukaan(landmarks) >= 8) {
      return 'R';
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

    if (crossedBySign || crossedBySeg) {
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
    if (_sudutBukaan(landmarks) >= 22) return 'V';
    final membuka = indexToMiddle >= 0.48;
    if (membuka && !ibuMenahan) return 'V';
    // Rapat: ibu jari menahan manis/kelingking terlipat = angka 2;
    // ibu jari terlipat di telapak (tidak menahan) + jari tegak
    // rapat = huruf U. Tanpa pembeda ibu jari ini U tidak pernah
    // terbaca (selalu dipilih 2).
    return ibuMenahan ? '2' : 'U';
  }

  // 3. HURUF O: Ujung ibu jari bertemu dekat dengan ujung telunjuk/tengah membentuk lingkaran
  if (
    !pinkyStraight &&
    !ringStraight &&
    (thumbToIndex < 0.42 || (thumbToIndex < 0.48 && thumbToMiddle < 0.48))
  ) {
    return 'O';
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
    if (!(bTip.y < bBase.y && _abs(bTip.y - bBase.y) > _abs(bTip.x - bBase.x))) continue;
    final lainPalm = _dist(lain[_Lm.WRIST], lain[_Lm.MIDDLE_MCP]);
    if (lainPalm < 0.01) continue;
    bool terbuka(int m, int pp, int t) => _isFingerOpenRelaxed(lain, m, pp, t);
    final idxL = terbuka(_Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP);
    final midL = terbuka(_Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP);
    final rngL = terbuka(_Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP);
    final idxDx = lain[_Lm.INDEX_TIP].x - lain[_Lm.INDEX_MCP].x;
    final idxDy = lain[_Lm.INDEX_TIP].y - lain[_Lm.INDEX_MCP].y;
    final midDx = lain[_Lm.MIDDLE_TIP].x - lain[_Lm.MIDDLE_MCP].x;
    final midDy = lain[_Lm.MIDDLE_TIP].y - lain[_Lm.MIDDLE_MCP].y;
    final idxMendatar = _abs(idxDx) > _abs(idxDy) * 1.1;
    final midMendatar = _abs(midDx) > _abs(midDy) * 1.1;
    final idxMenurun = idxDy > _abs(idxDx) * 0.8;
    final midMenurun = midDy > _abs(midDx) * 0.8;
    final dekatBatang = _pointToSegment(lain[_Lm.INDEX_TIP], bBase, bTip).dist / maxPalm < 1.7 ||
        _pointToSegment(lain[_Lm.MIDDLE_TIP], bBase, bTip).dist / maxPalm < 1.7 ||
        _dist(lain[_Lm.THUMB_TIP], bTip) / maxPalm < 1.4;
    if (!dekatBatang) continue;
    // F: telunjuk+tengah tangan lain MENDATAR menyentuh batang.
    if (idxL && midL && idxMendatar && midMendatar) return 'F';
    // H: hanya telunjuk tangan lain mendatar, ibu jari bertemu.
    if (idxL && !midL && idxMendatar &&
        _dist(batang[_Lm.THUMB_TIP], lain[_Lm.THUMB_TIP]) / maxPalm < 1.3) {
      return 'H';
    }
    // K: telunjuk+tengah tangan lain MENURUN di sisi batang.
    if (idxL && midL && idxMenurun && midMenurun) return 'K';
    // P: lengkung ibu jari-telunjuk tangan lain di atas ujung batang.
    final lengkung = _dist(lain[_Lm.THUMB_TIP], lain[_Lm.INDEX_TIP]) / lainPalm;
    if (lengkung < 0.9 && !midL && !rngL &&
        _dist(lain[_Lm.INDEX_TIP], bTip) / maxPalm < 1.5) {
      return 'P';
    }
    // S: tangan lain membentuk C mendatar, ujungnya bertemu batang.
    if (lengkung >= 0.42 && lengkung < 1.35 && idxMendatar && !midL &&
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

    // HURUF K: telunjuk tegak vertikal setinggi/lebih tinggi dari pangkal 2 jari yang menyentuh sisi batangnya
    if (stemVertical && stemTip.y < vCenter.y + 0.05 * maxPalm) {
      final idxTouch = _pointToSegment(vHand[_Lm.INDEX_TIP], stemBase, stemTip).dist / maxPalm;
      final midTouch = _pointToSegment(vHand[_Lm.MIDDLE_TIP], stemBase, stemTip).dist / maxPalm;
      final sideOffset = _abs(vHand[_Lm.MIDDLE_MCP].x - stemBase.x) / maxPalm;
      if (math.min(idxTouch, midTouch) < 1.2 && sideOffset > 0.25) {
        return 'K';
      }
    }

    // HURUF Y: satu tangan membentuk V di atas, telunjuk tangan lainnya lurus di bagian bawahnya
    if (aIsV || bIsV) {
      final nearBase = _dist(stemTip, vCenter) / avgPalm < 1.35;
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
      if (math.min(dIdx, math.min(dMid, dRng)) < 1.35) {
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
      if (stemVertical && math.min(idxNear, thumbNear) < 1.15) {
        return curvePred == 'C' ? 'D' : 'P';
      }
      // HURUF Q: tangan membentuk O + telunjuk miring/menunjuk masuk ke bawah lingkaran O sebagai ekor Q
      if (!stemVertical && curvePred != 'C') {
        final oCenter = TitikTangan((curveHand[_Lm.THUMB_TIP].x + curveHand[_Lm.INDEX_TIP].x) / 2, (curveHand[_Lm.THUMB_TIP].y + curveHand[_Lm.INDEX_TIP].y) / 2);
        if (_dist(stemTip, oCenter) / maxPalm < 1.7) {
          return 'Q';
        }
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
  if (ringStraightA || pinkyStraightA || ringStraightB || pinkyStraightB) return null;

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
    if (touchDist / avgPalm < 0.65 && absCos < 0.45) {
      return 'T';
    }
  }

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
  // Semua ujung jari benar-benar berkumpul dekat ibu jari; pada O
  // ujung jari manis/kelingking yang terlipat masih jauh dari ibu jari.
  return tidakAdaJariTegak &&
      keTelunjuk < 0.5 &&
      keTengah < 0.45 &&
      keManis < 0.4 &&
      keKelingking < 0.8;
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
String? klasifikasiTerpadu(List<List<TitikTangan>> hands) {
  final valid = hands.where((h) => h.length >= 21).toList();
  if (valid.isEmpty) return null;

  if (valid.length >= 2) {
    final hurufDua = _hurufDuaTangan(valid[0], valid[1]);
    if (hurufDua != null) return hurufDua;
    final angka = klasifikasiAngka(valid);
    if (angka != null) return angka;
    for (final hand in valid) {
      final satu = klasifikasiTerpadu([hand]);
      if (satu != null) return satu;
    }
    return null;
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
  // 1 = telunjuk saja tanpa ibu jari (I memakai kelingking).
  if (telunjuk && !tengah && !manis && !kelingking && !ibuTerbuka) {
    // Telunjuk melengkung adalah C, bukan 1.
    final huruf = _hurufSatuTangan(lm);
    if (huruf == 'C') return 'C';
    // Telunjuk mendatar/menurun bukan 1 (arah penentu, sama
    // seperti 3 tegak vs E mendatar).
    final a = _arahJari(lm);
    if (a.dy >= -0.02) return null;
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
  // 2: telunjuk+tengah tegak, manis/kelingking terlipat ditahan
  // ibu jari, tidak menyilang (R) — sama dengan pembeda U/V/2.
  if (telunjuk && tengah && !manis && !kelingking) {
    final mcpDx = lm[_Lm.INDEX_MCP].x - lm[_Lm.MIDDLE_MCP].x;
    final tipDx = lm[_Lm.INDEX_TIP].x - lm[_Lm.MIDDLE_TIP].x;
    final ibuMenahan =
        _dist(lm[_Lm.THUMB_TIP], lm[_Lm.RING_MCP]) / palm < 0.55 ||
            _dist(lm[_Lm.THUMB_TIP], lm[_Lm.PINKY_MCP]) / palm < 0.55;
    if (mcpDx * tipDx >= 0 && ibuMenahan) return '2';
    return null;
  }
  // 1: telunjuk saja tegak ke atas tanpa ibu jari (L memakai
  // ibu jari, I kelingking, C melengkung tidak lurus).
  if (telunjuk && !tengah && !manis && !kelingking && !ibuTerbuka) {
    if (_arahJari(lm).dy < -0.02) return '1';
  }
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

  bool _poseZ(List<TitikTangan> lm) =>
      _jariPanjang(lm, _Lm.INDEX_MCP, _Lm.INDEX_PIP, _Lm.INDEX_TIP) &&
      !_jariPanjang(lm, _Lm.MIDDLE_MCP, _Lm.MIDDLE_PIP, _Lm.MIDDLE_TIP) &&
      !_jariPanjang(lm, _Lm.RING_MCP, _Lm.RING_PIP, _Lm.RING_TIP) &&
      !_jariPanjang(lm, _Lm.PINKY_MCP, _Lm.PINKY_PIP, _Lm.PINKY_TIP);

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
    final cutoff = nowMs - 2200;
    _j.removeWhere((p) => p.t < cutoff);
    _z.removeWhere((p) => p.t < cutoff);
    if (hands.length != 1 || hands[0].length < 21) return null;
    final lm = hands[0];
    if (_poseJ(lm)) {
      final pt = lm[_Lm.PINKY_TIP];
      _dorong(_j, pt.x, pt.y, nowMs);
      if (_deteksiJ(_j)) {
        _terkunci = 'J';
        _terkunciSampai = nowMs + 1850;
        return 'J';
      }
    } else if (_j.isNotEmpty && nowMs - _j.last.t > 900) {
      _j.clear();
    }
    if (_poseZ(lm)) {
      final pt = lm[_Lm.INDEX_TIP];
      _dorong(_z, pt.x, pt.y, nowMs);
      if (_deteksiZ(_z)) {
        _terkunci = 'Z';
        _terkunciSampai = nowMs + 1850;
        return 'Z';
      }
    } else if (_z.isNotEmpty && nowMs - _z.last.t > 900) {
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
    if (trail.length < 7) return false;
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
        if (_abs(dx1) < 0.04 || _abs(dy1) > _abs(dx1) * 0.95) continue;
        for (var k = j + 1; k < n - 1; k++) {
          final dx2 = pts[k].x - pts[j].x;
          final dy2 = pts[k].y - pts[j].y;
          if (dy2 < 0.035 || dx1 * dx2 >= 0 || _abs(dx2) < 0.03) continue;
          for (var m = k + 1; m < n; m++) {
            final dx3 = pts[m].x - pts[k].x;
            final dy3 = pts[m].y - pts[k].y;
            if (dx1 * dx3 > 0 && _abs(dx3) >= 0.04 && _abs(dy3) <= _abs(dx3) * 1.0) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }
}
