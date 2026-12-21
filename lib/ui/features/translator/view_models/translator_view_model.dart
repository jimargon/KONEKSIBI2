import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:isyarat/data/services/bisindo_classifier.dart';
import 'package:isyarat/data/services/hand_landmarker/hand_landmarker.dart';

/// Penerjemah langsung A-Z, 0-9, dan gerakan sapaan menyatu satu
/// kamera (MediaPipe web + model sapaan), tanpa suara, tanpa
/// ejaan/kalimat (keputusan Azis 19-20 Des 2026). Huruf/angka
/// terbaca seketika; kata sapaan tampil besar beberapa detik bila
/// gerakan ~2 detik skornya melewati ambang di sisi JS.
class TranslatorViewModel extends ChangeNotifier {
  Timer? _timer;
  final PelacakGerakanJZ _pelacak = PelacakGerakanJZ();

  String? hasil;

  /// Kata sapaan yang sedang ditampilkan besar (mengalahkan
  /// huruf/angka sesaat), null bila tidak ada.
  String? kataSapaan;
  int _sapaanPadaTerakhir = 0;
  DateTime? _kataSampai;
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
    // 33ms (~30x/detik) supaya kerangka mengikuti gerakan
    // selancar kamera, bukan 20x/detik seperti sebelumnya.
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _baca());
  }

  /// Matikan pembacaan titik dan MediaPipe (pindah tab).
  void berhenti() {
    _timer?.cancel();
    _timer = null;
    berhentiTitikTangan();
    titikTangan = const [];
    hasil = null;
    kataSapaan = null;
    _kataSampai = null;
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
    // Kata sapaan baru dari model: tampil besar 3 detik.
    final sapaan = sapaanTerbaru();
    if (sapaan != null && sapaan.pada != _sapaanPadaTerakhir) {
      _sapaanPadaTerakhir = sapaan.pada;
      kataSapaan = sapaan.label.replaceAll('_', ' ');
      _kataSampai = sekarang.add(const Duration(seconds: 3));
    } else if (_kataSampai != null && sekarang.isAfter(_kataSampai!)) {
      kataSapaan = null;
      _kataSampai = null;
    }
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
