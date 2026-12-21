import 'dart:convert';
import 'dart:js_interop';
import '../bisindo_classifier.dart';

@JS('koneksibiMulaiTitikTangan')
external void _mulai();
@JS('koneksibiBerhentiTitikTangan')
external void _berhenti();
@JS('koneksibiStatusTitikTangan')
external JSString? _status();
@JS('koneksibiTitikTanganTerbaru')
external JSString? _terbaru();

bool get titikTanganTersedia => true;
void mulaiTitikTangan() {
  try {
    _mulai();
  } catch (_) {}
}

void berhentiTitikTangan() {
  try {
    _berhenti();
  } catch (_) {}
}

String get statusTitikTangan {
  try {
    return _status()?.toDart ?? 'Memuat MediaPipe...';
  } catch (_) {
    return 'MediaPipe belum termuat. Periksa koneksi internet lalu muat ulang.';
  }
}

/// Titik tangan + ukuran video kamera (piksel) dari bingkai terakhir.
/// Ukuran video perlu untuk menggambar kerangka tepat di atas gambar
/// kamera yang terpotong object-fit: cover.
String? _teksTerakhir;
({List<List<TitikTangan>> tangan, double lebarVideo, double tinggiVideo, String? angkaModel, bool modelAngkaSiap})?
    _bingkaiTerakhir;

({List<List<TitikTangan>> tangan, double lebarVideo, double tinggiVideo, String? angkaModel, bool modelAngkaSiap})
    bingkaiTitikTanganTerbaru() {
  try {
    final teks = _terbaru()?.toDart;
    // Bingkai yang sama (Dart membaca 60x/detik, kamera 30fps)
    // tidak diurai ulang: kembalikan hasil urai terakhir.
    if (teks != null && teks == _teksTerakhir && _bingkaiTerakhir != null) {
      return _bingkaiTerakhir!;
    }
    if (teks == null || teks.isEmpty) {
      return (tangan: const [], lebarVideo: 0, tinggiVideo: 0, angkaModel: null, modelAngkaSiap: false);
    }
    final data = jsonDecode(teks);
    // Format lama: daftar tangan saja. Format baru: {w, h, tangan}.
    final List daftar;
    var lebar = 0.0;
    var tinggi = 0.0;
    String? angkaModel;
    var modelAngkaSiap = false;
    if (data is Map) {
      daftar = (data['tangan'] as List?) ?? const [];
      lebar = (data['w'] as num?)?.toDouble() ?? 0;
      tinggi = (data['h'] as num?)?.toDouble() ?? 0;
      // Angka 0-9 dari model v2 di JS; null = BUKAN_ISYARAT /
      // belum yakin, tidak ditampilkan.
      angkaModel = data['angka'] as String?;
      modelAngkaSiap = data['modelAngkaSiap'] == true;
    } else {
      daftar = data as List;
    }
    final tangan = daftar.map((t) {
      return (t as List).map((p) {
        final titik = p as List;
        return TitikTangan(
          (titik[0] as num).toDouble(),
          (titik[1] as num).toDouble(),
        );
      }).toList();
    }).toList();
    final hasil = (tangan: tangan, lebarVideo: lebar, tinggiVideo: tinggi, angkaModel: angkaModel, modelAngkaSiap: modelAngkaSiap);
    _teksTerakhir = teks;
    _bingkaiTerakhir = hasil;
    return hasil;
  } catch (_) {
    return (tangan: const [], lebarVideo: 0, tinggiVideo: 0, angkaModel: null, modelAngkaSiap: false);
  }
}

List<List<TitikTangan>> titikTanganTerbaru() =>
    bingkaiTitikTanganTerbaru().tangan;
