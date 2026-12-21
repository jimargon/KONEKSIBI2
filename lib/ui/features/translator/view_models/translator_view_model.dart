import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:isyarat/data/services/bisindo_classifier.dart';
import 'package:isyarat/data/services/hand_landmarker/hand_landmarker.dart';

/// Penerjemah langsung huruf A-Z dan angka 0-9 saja satu kamera
/// (keputusan Azis 21 Des 2026: gerakan sapaan dimatikan dari
/// kamera, fokus huruf/angka tidak tertukar; sapaan tetap di
/// Kamus/modul/kuis). J/Z tetap gerakan huruf.
class TranslatorViewModel extends ChangeNotifier {
  Timer? _timer;
  final PelacakGerakanJZ _pelacak = PelacakGerakanJZ();

  String? hasil;

  List<List<TitikTangan>> titikTangan = const [];

  /// Titik tangan untuk kerangka saja: diperbarui tiap bingkai
  /// baru (~60x/detik) tanpa membangun ulang seluruh halaman.
  final ValueNotifier<List<List<TitikTangan>>> titikNotifier =
      ValueNotifier(const []);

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

  /// Temporal smoothing (perbaikan 21 Des 2026): riwayat hasil
  /// 7 bingkai kamera terakhir (bingkai baru saja, bukan bacaan
  /// ulang 60x/detik). Huruf/angka hanya tampil bila menang
  /// majority voting >=4 dari 7 (hold-to-confirm), jadi satu
  /// bingkai menyimpang tidak mengedipkan hasil. J/Z dikecualikan:
  /// pelacak gerakannya sudah mengunci lintasan.
  final List<String?> _riwayatHasil = [];
  List<List<TitikTangan>>? _tanganTerakhirDihitung;

  void mulai() {
    if (!titikTanganTersedia) {
      status = statusTitikTangan;
      notifyListeners();
      return;
    }
    mulaiTitikTangan();
    _timer?.cancel();
    // 16ms (~60x/detik) supaya kerangka mengikuti kamera
    // secepat mungkin; bingkai yang sama tidak diurai ulang
    // (cache di bridge) dan halaman hanya dibangun ulang
    // bila hasil/status benar berubah.
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _baca());
  }

  /// Matikan pembacaan titik dan MediaPipe (pindah tab).
  void berhenti() {
    _timer?.cancel();
    _timer = null;
    berhentiTitikTangan();
    titikTangan = const [];
    titikNotifier.value = const [];
    _riwayatHasil.clear();
    _tanganTerakhirDihitung = null;
    hasil = null;
    notifyListeners();
  }

  void _baca() {
    final hasilLama = hasil;
    final statusLama = status;
    final jumlahLama = titikTangan.length;
    final bingkai = bingkaiTitikTanganTerbaru();
    titikTangan = bingkai.tangan;
    if (!identical(titikNotifier.value, titikTangan)) {
      titikNotifier.value = titikTangan;
    }
    if (bingkai.lebarVideo > 0 && bingkai.tinggiVideo > 0) {
      lebarVideo = bingkai.lebarVideo;
      tinggiVideo = bingkai.tinggiVideo;
    }
    status = statusTitikTangan;
    // Klasifikasi memakai titik terkoreksi aspek rasio video
    // (x dikali lebar/tinggi); kerangka tetap titik mentah.
    final tanganKlasifikasi =
        koreksiAspekRasio(titikTangan, lebarVideo, tinggiVideo);
    final bingkaiBaru = !identical(_tanganTerakhirDihitung, titikTangan);
    if (bingkaiBaru) _tanganTerakhirDihitung = titikTangan;
    String? baru;
    if (titikTangan.isNotEmpty) {
      // Urutan: gerakan J/Z, lalu angka 0-9 dari model v2
      // (dipasang 21 Des 2026 atas instruksi Azis untuk dicoba;
      // angka 1 masih lemah), lalu huruf A-Z aturan bentuk.
      // Bila model siap, angka aturan bentuk tidak ditampilkan
      // supaya yang teruji benar-benar modelnya; bila model
      // gagal dimuat, aturan bentuk jadi cadangan.
      baru = _pelacak.update(
        tanganKlasifikasi,
        DateTime.now().millisecondsSinceEpoch,
      );
      // Angka dua tangan 6-9 dari aturan didahulukan dari model:
      // model 6-9 satu penutur dan 8 Azis terbaca 9 (21 Des 2026).
      // Huruf dua tangan tetap menang di dalam klasifikasiTerpadu.
      if (baru == null && titikTangan.length >= 2) {
        final aturanDua = klasifikasiTerpadu(tanganKlasifikasi);
        if (aturanDua != null && '6789'.contains(aturanDua)) {
          baru = aturanDua;
        }
      }
      // Huruf aturan yang jelas menang dari model angka: model
      // menebak W/V/F jadi 2 (tes Azis 21 Des 2026). Pose angka 2
      // asli terbaca '2' oleh aturan, bukan huruf, jadi aman.
      if (baru == null) {
        final aturanHuruf = klasifikasiTerpadu(tanganKlasifikasi);
        if (aturanHuruf != null &&
            !'0123456789'.contains(aturanHuruf)) {
          baru = aturanHuruf;
        }
      }
      if (baru == null && bingkai.angkaModel != null) {
        baru = bingkai.angkaModel;
      }
      if (baru == null) {
        final aturan = klasifikasiTerpadu(tanganKlasifikasi);
        final aturanAngka =
            aturan != null && '0123456789'.contains(aturan);
        // Angka dua tangan 6-9 dari aturan tetap ditampilkan
        // walau model siap: model 6-9 baru satu penutur dan
        // menolak 8/9 Azis, lalu jatuh ke huruf M/N (21 Des 2026).
        final angkaDuaTangan = aturanAngka &&
            titikTangan.length >= 2 &&
            '6789'.contains(aturan);
        // Penyelamat geometri ketat (tes Azis 21 Des 2026: 0, 2,
        // 4, 5 tidak terbaca, 1 susah — model menolak di ambang
        // 0,5 dan angka aturan disembunyikan, jadi kosong).
        // Pola 0/1/2/4/5 yang jelas dan tidak menabrak huruf
        // tetap tampil dari aturan bila model menolak.
        final angkaJelas = aturanAngka &&
            angkaGeometriJelas(tanganKlasifikasi) == aturan;
        if (!aturanAngka ||
            !bingkai.modelAngkaSiap ||
            angkaDuaTangan ||
            angkaJelas) {
          baru = aturan;
        }
      }
    }
    final sekarang = DateTime.now();
    // Temporal smoothing: majority voting 7 bingkai terakhir,
    // minimal 4 konsisten, sebelum hasil dikonfirmasi tampil.
    // Hanya bingkai kamera baru yang masuk buffer (bacaan ulang
    // bingkai yang sama tidak dihitung). J/Z langsung tampil
    // karena pelacak gerakannya sudah mengunci lintasan.
    if (bingkaiBaru && baru != 'J' && baru != 'Z') {
      _riwayatHasil.add(baru);
      if (_riwayatHasil.length > 7) _riwayatHasil.removeAt(0);
      final hitung = <String, int>{};
      var kosong = 0;
      for (final r in _riwayatHasil) {
        if (r == null) {
          kosong++;
        } else {
          hitung[r] = (hitung[r] ?? 0) + 1;
        }
      }
      String? pemenang;
      var suaraTerbanyak = 0;
      hitung.forEach((label, suara) {
        if (suara > suaraTerbanyak) {
          suaraTerbanyak = suara;
          pemenang = label;
        }
      });
      if (pemenang != null && suaraTerbanyak >= 4) {
        baru = pemenang;
      } else if (kosong >= 4) {
        baru = null;
      } else {
        // Belum ada yang menang: tahan hasil yang sedang tampil.
        baru = hasil;
      }
    }
    if (baru != null) {
      hasil = baru;
      _hasilTerakhirPada = sekarang;
    } else if (_hasilTerakhirPada == null ||
        sekarang.difference(_hasilTerakhirPada!).inMilliseconds > 600) {
      // Tahan hasil terakhir 600ms supaya tidak berkedip.
      hasil = null;
    }
    if (hasil != hasilLama ||
        status != statusLama ||
        titikTangan.length != jumlahLama) {
      notifyListeners();
    }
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
    titikNotifier.dispose();
    berhentiTitikTangan();
    super.dispose();
  }
}
