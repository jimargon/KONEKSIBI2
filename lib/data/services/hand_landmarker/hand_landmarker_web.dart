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

List<List<TitikTangan>> titikTanganTerbaru() {
  try {
    final teks = _terbaru()?.toDart;
    if (teks == null || teks.isEmpty) return const [];
    final data = jsonDecode(teks) as List;
    return data.map((tangan) {
      return (tangan as List).map((p) {
        final titik = p as List;
        return TitikTangan(
          (titik[0] as num).toDouble(),
          (titik[1] as num).toDouble(),
        );
      }).toList();
    }).toList();
  } catch (_) {
    return const [];
  }
}
