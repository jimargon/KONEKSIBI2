import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:isyarat/data/services/bisindo_classifier.dart';
import 'package:isyarat/data/services/hand_landmarker/hand_landmarker.dart';

/// Penerjemah langsung A-Z dan 0-9 satu mode (MediaPipe web), tanpa
/// suara, tanpa ejaan/kalimat (keputusan Azis 19 Des 2026). Hasil
/// yang sedang terbaca tampil besar dan berganti mengikuti tangan.
class TranslatorViewModel extends ChangeNotifier {
  Timer? _timer;
  final PelacakGerakanJZ _pelacak = PelacakGerakanJZ();

  String? hasil;
  List<List<TitikTangan>> titikTangan = const [];

  /// Ukuran video kamera (piksel), untuk menggambar kerangka tangan
  /// tepat di atas gambar yang terpotong object-fit: cover.
  double lebarVideo = 0;
  double tinggiVideo = 0;
  String status = 'Menyiapkan kamera...';
  bool kameraSiap = false;
  String? pesanKamera;
  bool _bannerDitutup = false;
  bool get bannerDitutup => _bannerDitutup;
  DateTime? _hasilTerakhirPada;

  void mulai() {
    if (!titikTanganTersedia) {
      status = statusTitikTangan;
      notifyListeners();
      return;
    }
    mulaiTitikTangan();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _baca());
  }

  /// Matikan pembacaan titik dan MediaPipe (pindah tab).
  void berhenti() {
    _timer?.cancel();
    _timer = null;
    berhentiTitikTangan();
    titikTangan = const [];
    hasil = null;
    notifyListeners();
  }

  void _baca() {
    final bingkai = bingkaiTitikTanganTerbaru();
    titikTangan = bingkai.tangan;
    if (bingkai.lebarVideo > 0 && bingkai.tinggiVideo > 0) {
      lebarVideo = bingkai.lebarVideo;
      tinggiVideo = bingkai.tinggiVideo;
    }
    status = statusTitikTangan;
    String? baru;
    if (titikTangan.isNotEmpty) {
      baru = _pelacak.update(
            titikTangan,
            DateTime.now().millisecondsSinceEpoch,
          ) ??
          klasifikasiTerpadu(titikTangan);
    }
    final sekarang = DateTime.now();
    if (baru != null) {
      hasil = baru;
      _hasilTerakhirPada = sekarang;
    } else if (_hasilTerakhirPada == null ||
        sekarang.difference(_hasilTerakhirPada!).inMilliseconds > 600) {
      // Tahan hasil terakhir 600ms supaya tidak berkedip.
      hasil = null;
    }
    notifyListeners();
  }

  void onCameraReady() {
    kameraSiap = true;
    pesanKamera = null;
    notifyListeners();
  }

  void onCameraError(String pesan) {
    pesanKamera = pesan;
    notifyListeners();
  }

  void tutupBanner() {
    _bannerDitutup = true;
    notifyListeners();
  }

  void bukaBannerLagi() {
    _bannerDitutup = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    berhentiTitikTangan();
    super.dispose();
  }
}
