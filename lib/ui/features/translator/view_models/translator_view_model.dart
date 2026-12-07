import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/data/services/tts_service.dart';
import 'package:isyarat/domain/models/translation_history_item.dart';

class TranslatorViewModel extends ChangeNotifier {
  final GestureDetectionService _gestureDetectionService;
  final TtsService? _ttsService;

  bool _isSentenceMode = false;
  bool _isFrozen = false;
  bool _isSpeaking = false;
  bool _isOfflineMode = true;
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
  final List<TranslationHistoryItem> _history = [];

  StreamSubscription? _detectionSubscription;

  TranslatorViewModel({
    GestureDetectionService? gestureDetectionService,
    TtsService? ttsService,
  }) : _gestureDetectionService =
            gestureDetectionService ?? GestureDetectionService(),
        _ttsService = ttsService {
    _populateInitialHistory();
  }

  GestureDetectionService get gestureService => _gestureDetectionService;
  CameraDetectionState get cameraState => _gestureDetectionService.state;

  bool get isSentenceMode => _isSentenceMode;
  bool get isFrozen => _isFrozen;
  bool get isSpeaking => _isSpeaking;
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
    if (_isOfflineMode && !_isModelLoaded) {
      return 'Mode Offline — belum ada model';
    }
    return 'Mode $modeLabel Aktif';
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
  List<TranslationHistoryItem> get history => List.unmodifiable(_history);

  void _populateInitialHistory() {
    // Riwayat dikosongkan dengan sengaja: tidak ada riwayat palsu.
    // Sebelumnya file ini mengisi riwayat HALO / NAMA SAYA / SENANG BERTEMU
    // dengan confidence palsu 0.88-0.95, padahal belum ada deteksi sama sekali.
    // Riwayat hanya terisi dari deteksi lewat addCurrentToHistory().
  }

  void startSession() {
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
      _currentContextSentence = 'Kamera Belum Terhubung';
    }
    if (_isOfflineMode) {
      _loadOfflineModel();
    }
    notifyListeners();
  }

  void stopSession() {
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
        'Model offline belum ada. Lihat docs/BISINDO_REFERENCE.md untuk dataset publik.';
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

  void clearHistory() {
    _history.clear();
    notifyListeners();
  }

  void addCurrentToHistory() {
    if (_currentWord.isEmpty || _currentWord == '...') return;
    final item = TranslationHistoryItem(
      id: 'hist_${DateTime.now().millisecondsSinceEpoch}',
      word: _currentWord,
      contextSentence: _currentContextSentence,
      confidence: _currentConfidence,
      timestamp: DateTime.now(),
    );
    _history.insert(0, item);
    notifyListeners();
  }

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

  /// Membacakan teks dengan suara sungguhan (flutter_tts, di Web memakai
  /// SpeechSynthesis bawaan browser). Mengembalikan true kalau suara
  /// benar-benar diputar. Kalau tidak ada teks untuk dibacakan ("..." /
  /// kosong) atau TTS tidak tersedia di perangkat ini, mengembalikan false
  /// — pemanggil menampilkan keterangan jujur, bukan pura-pura bersuara.
  /// Sebelumnya fungsi ini cuma delay simulasi 1,2 detik tanpa suara.
  Future<bool> speakText(String text) async {
    if (text.trim().isEmpty || text.trim() == '...') return false;
    if (_isSpeaking) return false;
    final tts = _ttsService;
    if (tts == null) return false;
    _isSpeaking = true;
    notifyListeners();
    final ok = await tts.speak(text);
    _isSpeaking = false;
    notifyListeners();
    return ok;
  }

  @override
  void dispose() {
    stopSession();
    _detectionSubscription?.cancel();
    super.dispose();
  }
}
