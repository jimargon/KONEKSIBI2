import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/data/services/real_detection_service.dart';

class TranslatorViewModel extends ChangeNotifier {
  final GestureDetectionService _gestureDetectionService;

  bool _isSentenceMode = false;
  bool _isFrozen = false;
  bool _isOfflineMode = false;
  bool _isCameraActive = false;
  bool _isModelLoaded = false;
  // Banner izin kamera sudah ditutup pengguna (X) — penutupan ini
  // melekat selama halaman Penerjemah hidup (ronde 8). Sebelumnya
  // penanda tutup hanya ada di State tampilan, jadi kalau State itu
  // dibuat ulang (mis. pohon widget dibangun ulang) banner bisa muncul
  // lagi walau sudah ditutup. Penanda di sini bertahan karena view
  // model hidup lebih lama dari satu State tampilan. Hanya tombol
  // "Aktifkan Izin Kamera" yang boleh membukanya lagi.
  bool _cameraBannerDismissed = false;
  String? _cameraErrorMessage;
  String? _modelErrorMessage;
  String _currentWord = '...';
  String _currentContextSentence =
      'Arahkan kamera untuk mendeteksi isyarat baru.';
  double _currentConfidence = 0.0;

  // --- Server laptop (deteksi angka 1-5) ---
  // Alamat diisi pengguna (IP laptop di WiFi yang sama, contoh
  // http://192.168.1.10:8000) dan tersimpan di perangkat.
  static const String _kunciAlamatServer = 'alamat_server_penerjemah';
  String _alamatServer = kIsWeb ? 'http://localhost:8000' : '';
  bool _serverTerhubung = false;
  bool _sedangCekServer = false;
  bool _sedangDeteksi = false;
  String? _pesanServer;

  // --- Live translate (keputusan Azis 18 Des 2026) ---
  // Selama live menyala, gambar kamera diambil otomatis tiap
  // 1 detik dan dikirim ke server; hasil angka berganti sendiri.
  bool _liveAktif = false;
  Timer? _timerLive;
  bool _sedangKirimLive = false;
  int _gagalLiveBerturut = 0;
  // Pengambil gambar didaftarkan tampilan (pemilik CameraController).
  Future<Uint8List?> Function()? _ambilGambarLive;

  String get alamatServer => _alamatServer;
  bool get serverTerhubung => _serverTerhubung;
  bool get sedangCekServer => _sedangCekServer;
  bool get sedangDeteksi => _sedangDeteksi;
  String? get pesanServer => _pesanServer;
  bool get liveAktif => _liveAktif;

  StreamSubscription? _detectionSubscription;

  TranslatorViewModel({
    GestureDetectionService? gestureDetectionService,
  }) : _gestureDetectionService =
            gestureDetectionService ?? GestureDetectionService();

  GestureDetectionService get gestureService => _gestureDetectionService;
  CameraDetectionState get cameraState => _gestureDetectionService.state;

  bool get isSentenceMode => _isSentenceMode;
  bool get isFrozen => _isFrozen;
  bool get isOfflineMode => _isOfflineMode;

  /// Satu sumber kebenaran untuk label mode — dipakai chip DAN bar bawah,
  /// supaya keduanya tidak pernah kebalik. Sebelumnya chip dan bar bawah
  /// bisa menunjukkan mode yang berlawanan.
  String get modeLabel => _isOfflineMode ? 'Offline' : 'Online';

  /// Label pill mode yang jujur soal model: sebelumnya pill selalu
  /// menulis "Mode Offline Aktif" (murni posisi toggle) padahal banner
  /// di bawahnya bilang "Model offline belum ada" — keduanya benar
  /// sendiri-sendiri tapi bertentangan kalau ditampilkan bersamaan.
  /// Sekarang kata "Aktif" tidak dipakai kalau modenya offline tapi
  /// modelnya tidak ada.
  String get modePillLabel {
    if (_isOfflineMode) {
      return 'Mode Offline — belum ada model';
    }
    return _serverTerhubung
        ? 'Server terhubung — angka 1-5'
        : 'Server laptop — belum terhubung';
  }

  /// Deteksi live nyata hanya ada kalau layanan deteksi memakai server
  /// sungguhan. Kalau tidak, hasil live harus tetap kosong.
  bool get isLiveDetectionAvailable =>
      _gestureDetectionService.isUsingRealServer;
  bool get isCameraActive => _isCameraActive;
  bool get isModelLoaded => _isModelLoaded;
  bool get cameraBannerDismissed => _cameraBannerDismissed;

  /// Menutup banner izin kamera (dari X). Satu-satunya jalan membuka
  /// lagi adalah resetCameraBannerDismissed() lewat tombol
  /// "Aktifkan Izin Kamera".
  void dismissCameraBanner() {
    if (_cameraBannerDismissed) return;
    _cameraBannerDismissed = true;
    notifyListeners();
  }

  void resetCameraBannerDismissed() {
    if (!_cameraBannerDismissed) return;
    _cameraBannerDismissed = false;
    notifyListeners();
  }
  String? get cameraErrorMessage => _cameraErrorMessage;
  String? get modelErrorMessage => _modelErrorMessage;
  String get currentWord => _currentWord;
  String get currentContextSentence => _currentContextSentence;
  double get currentConfidence => _currentConfidence;
  void startSession() {
    _muatAlamatServer();
    _isCameraActive = true;
    _cameraErrorMessage = null;
    // Deteksi simulasi TIDAK dijalankan: timer simulasi menghasilkan
    // prediksi palsu (misalnya 'TERIMA KASIH' 89-94%) walau kamera mati.
    // Deteksi hanya jalan kalau layanan memakai server sungguhan.
    if (_gestureDetectionService.isUsingRealServer) {
      _gestureDetectionService.startDetection();
      _gestureDetectionService.addListener(_onDetectionUpdate);
    } else {
      _currentWord = '...';
      _currentConfidence = 0.0;
      _currentContextSentence =
          'Isi alamat server laptop, tekan Cek Server, lalu arahkan kamera ke angka 1-5 dan tekan Cek Isyarat.';
    }
    if (_isOfflineMode) {
      _loadOfflineModel();
    }
    notifyListeners();
  }

  void stopSession() {
    berhentiLive();
    _isCameraActive = false;
    _gestureDetectionService.removeListener(_onDetectionUpdate);
    _gestureDetectionService.stopDetection();
    notifyListeners();
  }

  Future<void> _loadOfflineModel() async {
    // Jujur: belum ada file model offline di repo (lihat assets/model/).
    // Jangan pura-pura model sudah dimuat.
    _isModelLoaded = false;
    _modelErrorMessage =
        'Belum ada model offline di perangkat. Deteksi memakai server laptop (angka 1-5 satu tangan).';
    notifyListeners();
  }

  void toggleOfflineMode() {
    _isOfflineMode = !_isOfflineMode;
    // Jujur: mode Online bukan berarti sudah terhubung ke AI cloud —
    // online hanya berarti hasil diambil dari server, kalau server ada.
    // _isModelLoaded tidak lagi dipaksa true di mode Online.
    if (_isOfflineMode) {
      _loadOfflineModel();
      // Jujur: mode Offline dipilih bukan berarti deteksi jalan — belum
      // ada model offline yang terpasang, jadi deteksi belum bisa jalan.
      // Sebelumnya kalimat ini mengklaim "memproses isyarat di perangkat".
      _currentContextSentence =
          'Mode Offline dipilih, tapi belum ada model offline yang terpasang — deteksi belum bisa jalan.';
    } else {
      _modelErrorMessage = null;
      _isModelLoaded = false;
      _currentContextSentence = _isSentenceMode
          ? 'Mode Online aktif: hasil dari server (kalau server terhubung).'
          : 'Mode Online aktif: hasil dari server (kalau server terhubung).';
    }
    notifyListeners();
  }

  void setOfflineMode(bool offline) {
    if (_isOfflineMode == offline) return;
    _isOfflineMode = offline;
    if (_isOfflineMode) {
      _loadOfflineModel();
    } else {
      _modelErrorMessage = null;
      _isModelLoaded = false;
    }
    notifyListeners();
  }

  void onCameraReady() {
    _isCameraActive = true;
    _cameraErrorMessage = null;
    notifyListeners();
  }

  void onCameraError(String error) {
    berhentiLive();
    _cameraErrorMessage = error;
    // Kamera mati / izin ditolak: hasil live dikosongkan, jangan
    // tampilkan lagi hasil lama (misalnya 'TERIMA KASIH' 89-94%).
    _currentWord = '...';
    _currentConfidence = 0.0;
    _currentContextSentence = 'Kamera Belum Terhubung';
    notifyListeners();
  }

  void retryCamera() {
    _cameraErrorMessage = null;
    _isCameraActive = true;
    _gestureDetectionService.startDetection();
    notifyListeners();
  }

  void _onDetectionUpdate() {
    if (_isFrozen) return;
    // Abaikan prediksi simulasi: hanya prediksi dari server sungguhan
    // yang boleh tampil sebagai hasil live.
    if (!_gestureDetectionService.isUsingRealServer) return;

    final pred = _gestureDetectionService.state.latestPrediction;
    if (pred != null) {
      _currentWord = pred.label.toUpperCase();
      _currentConfidence = pred.confidence;
      if (_isSentenceMode) {
        _currentContextSentence = 'Memproses konteks kalimat untuk "$_currentWord"...';
      } else {
        _currentContextSentence =
            'Isyarat "$_currentWord" terdeteksi dengan format BISINDO kata tunggal.';
      }
      notifyListeners();
    }
  }

  Future<void> _muatAlamatServer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tersimpan = prefs.getString(_kunciAlamatServer);
      if (tersimpan != null && tersimpan.isNotEmpty) {
        _alamatServer = tersimpan;
        notifyListeners();
      }
    } catch (_) {}
  }

  String _rapikanAlamat(String alamat) {
    var a = alamat.trim();
    if (a.isEmpty) return a;
    if (!a.startsWith('http://') && !a.startsWith('https://')) {
      a = 'http://$a';
    }
    while (a.endsWith('/')) {
      a = a.substring(0, a.length - 1);
    }
    return a;
  }

  /// Cek server laptop: GET /health ke alamat yang diisi pengguna.
  Future<void> cekServer(String alamat) async {
    final rapi = _rapikanAlamat(alamat);
    if (rapi.isEmpty) {
      _serverTerhubung = false;
      _pesanServer =
          'Alamat server masih kosong. Isi IP laptopmu, contoh http://192.168.1.10:8000';
      notifyListeners();
      return;
    }
    _alamatServer = rapi;
    _sedangCekServer = true;
    _pesanServer = 'Menghubungi server...';
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kunciAlamatServer, rapi);
    } catch (_) {}
    final ok = await RealDetectionService(baseUrl: rapi).ping();
    _sedangCekServer = false;
    _serverTerhubung = ok;
    _pesanServer = ok
        ? 'Server terhubung. Arahkan kamera ke angka 1-5, lalu tekan Cek Isyarat.'
        : 'Server tidak terhubung. Pastikan server di laptop menyala, HP dan laptop satu WiFi, dan alamat IP-nya benar.';
    notifyListeners();
  }

  /// Kirim satu gambar kamera ke POST /detect dan tampilkan hasilnya.
  Future<void> deteksiDariGambar(Uint8List jpegBytes) async {
    if (!_serverTerhubung) {
      _pesanServer =
          'Server belum terhubung. Isi alamat server lalu tekan Cek Server dulu.';
      notifyListeners();
      return;
    }
    _sedangDeteksi = true;
    notifyListeners();
    final hasil =
        await RealDetectionService(baseUrl: _alamatServer).detectImage(jpegBytes);
    _sedangDeteksi = false;
    if (hasil == null) {
      _currentWord = '...';
      _currentConfidence = 0.0;
      _currentContextSentence =
          'Tidak ada tangan yang terbaca. Tunjukkan angka 1-5 dengan satu tangan di depan kamera, lalu tekan Cek Isyarat lagi.';
    } else {
      _currentWord = hasil.prediction.label.toUpperCase();
      _currentConfidence = hasil.prediction.confidence;
      _currentContextSentence = hasil.message.isNotEmpty
          ? hasil.message
          : 'Terdeteksi angka $_currentWord.';
    }
    notifyListeners();
  }

  /// Catat kegagalan mengambil gambar kamera supaya pesannya tampil
  /// menetap di kartu server dan area hasil, bukan hanya SnackBar
  /// sesaat yang mudah terlewat.
  void catatKegagalanAmbilGambar(String pesan) {
    _pesanServer = pesan;
    _currentWord = '...';
    _currentConfidence = 0.0;
    _currentContextSentence = pesan;
    notifyListeners();
  }

  /// Tampilan mendaftarkan cara mengambil satu gambar dari kamera
  /// yang sedang tampil. Mengembalikan null bila kamera belum aktif.
  void daftarkanPengambilGambarLive(
      Future<Uint8List?> Function()? pengambil) {
    _ambilGambarLive = pengambil;
  }

  /// Mulai live translate: gambar kamera dikirim ke server tiap
  /// 1 detik dan hasil angka berganti sendiri. Bila server belum
  /// terhubung, dicoba cek dulu; bila tetap gagal, live tidak jalan
  /// dan pesannya jujur.
  Future<void> mulaiLive(String alamat) async {
    if (_liveAktif) return;
    if (_ambilGambarLive == null) {
      _pesanServer =
          'Kamera belum aktif. Aktifkan izin kamera dulu, lalu tekan Mulai Live.';
      notifyListeners();
      return;
    }
    if (!_serverTerhubung) {
      await cekServer(alamat);
      if (!_serverTerhubung) return;
    }
    _liveAktif = true;
    _gagalLiveBerturut = 0;
    _pesanServer =
        'Live menyala: angka 1-5 dibaca tiap 1 detik. Tekan Berhenti Live untuk berhenti.';
    notifyListeners();
    _timerLive?.cancel();
    _timerLive =
        Timer.periodic(const Duration(seconds: 1), (_) => _tickLive());
    _tickLive();
  }

  /// Berhenti live translate dan matikan timernya. Aman dipanggil
  /// berkali-kali, termasuk dari dispose halaman.
  void berhentiLive({String? pesan}) {
    _timerLive?.cancel();
    _timerLive = null;
    if (!_liveAktif) return;
    _liveAktif = false;
    if (pesan != null) _pesanServer = pesan;
    notifyListeners();
  }

  Future<void> _tickLive() async {
    if (!_liveAktif || _sedangKirimLive || _sedangDeteksi) return;
    final pengambil = _ambilGambarLive;
    if (pengambil == null) {
      berhentiLive(
          pesan:
              'Live berhenti: kamera tidak aktif. Aktifkan kamera, lalu tekan Mulai Live lagi.');
      return;
    }
    _sedangKirimLive = true;
    try {
      final bytes = await pengambil();
      if (!_liveAktif) return;
      if (bytes == null) {
        berhentiLive(
            pesan:
                'Live berhenti: kamera tidak aktif. Aktifkan kamera, lalu tekan Mulai Live lagi.');
        return;
      }
      final rinci = await RealDetectionService(baseUrl: _alamatServer)
          .detectImageDetailed(bytes);
      if (!_liveAktif) return;
      if (rinci.serverGagal) {
        _gagalLiveBerturut++;
        if (_gagalLiveBerturut >= 3) {
          _serverTerhubung = false;
          berhentiLive(
              pesan:
                  'Live berhenti: server putus. Pastikan server di laptop menyala dan satu WiFi, lalu tekan Cek Server.');
        }
        return;
      }
      _gagalLiveBerturut = 0;
      final hasil = rinci.hasil;
      if (hasil == null) {
        _currentWord = '...';
        _currentConfidence = 0.0;
        _currentContextSentence =
            'Tidak ada tangan yang terbaca. Tunjukkan angka 1-5 dengan satu tangan di depan kamera.';
      } else {
        _currentWord = hasil.prediction.label.toUpperCase();
        _currentConfidence = hasil.prediction.confidence;
        _currentContextSentence = hasil.message.isNotEmpty
            ? hasil.message
            : 'Terdeteksi angka $_currentWord.';
      }
      notifyListeners();
    } catch (_) {
      if (!_liveAktif) return;
      _gagalLiveBerturut++;
      if (_gagalLiveBerturut >= 3) {
        _serverTerhubung = false;
        berhentiLive(
            pesan:
                'Live berhenti: server putus. Pastikan server di laptop menyala dan satu WiFi, lalu tekan Cek Server.');
      }
    } finally {
      _sedangKirimLive = false;
    }
  }

  void togglePause() {
    _isFrozen = !_isFrozen;
    notifyListeners();
  }

  void toggleFlash() {
    _gestureDetectionService.toggleFlash();
    notifyListeners();
  }

  void toggleCamera() {
    _gestureDetectionService.switchCamera();
    notifyListeners();
  }

  void setSentenceMode(bool sentence) {
    if (_isSentenceMode == sentence) return;
    _isSentenceMode = sentence;
    // Jangan tampilkan kalimat contoh palsu ('Terima kasih banyak...')
    // seolah-olah itu hasil deteksi.
    _currentContextSentence = _isSentenceMode
        ? 'Mode kalimat aktif: hasil deteksi akan dirangkai jadi kalimat.'
        : 'Mode kata tunggal aktif: arahkan kamera untuk mendeteksi isyarat baru.';
    notifyListeners();
  }

  void clearBuffer() {
    _currentWord = '...';
    _currentContextSentence = 'Mengarahkan kamera untuk mendeteksi isyarat baru.';
    _currentConfidence = 0.0;
    notifyListeners();
  }

  // Riwayat terjemahan dihapus (17 Desember 2026): tabel
  // translation_history dihapus atas keputusan Azis, dan daftar
  // riwayat sesi di halaman Penerjemah ikut dihilangkan.

  Future<void> copyText(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Teks "$text" disalin ke papan klip'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    berhentiLive();
    stopSession();
    _detectionSubscription?.cancel();
    super.dispose();
  }
}
