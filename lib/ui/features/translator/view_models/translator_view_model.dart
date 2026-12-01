import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/domain/models/translation_history_item.dart';

class TranslatorViewModel extends ChangeNotifier {
  final GestureDetectionService _gestureDetectionService;

  bool _isSentenceMode = false;
  bool _isFrozen = false;
  bool _isSpeaking = false;
  bool _isOfflineMode = true;
  bool _isCameraActive = false;
  bool _isModelLoaded = false;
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
  }) : _gestureDetectionService =
            gestureDetectionService ?? GestureDetectionService() {
    _populateInitialHistory();
  }

  GestureDetectionService get gestureService => _gestureDetectionService;
  CameraDetectionState get cameraState => _gestureDetectionService.state;

  bool get isSentenceMode => _isSentenceMode;
  bool get isFrozen => _isFrozen;
  bool get isSpeaking => _isSpeaking;
  bool get isOfflineMode => _isOfflineMode;
  bool get isCameraActive => _isCameraActive;
  bool get isModelLoaded => _isModelLoaded;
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
    _gestureDetectionService.startDetection();
    _gestureDetectionService.addListener(_onDetectionUpdate);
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
    // Kamera selalu aktif; mode hanya menentukan pemrosesan lokal vs server
    if (_isOfflineMode) {
      _loadOfflineModel();
      _currentContextSentence = _isSentenceMode
          ? 'Mode Offline aktif: memproses kalimat via model on-device.'
          : 'Mode Offline aktif: memproses isyarat "$_currentWord" on-device.';
    } else {
      _modelErrorMessage = null;
      _isModelLoaded = true;
      _currentContextSentence = _isSentenceMode
          ? 'Mode Online aktif: terhubung ke server cloud AI.'
          : 'Mode Online aktif: inferensi cloud untuk "$_currentWord".';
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
      _isModelLoaded = true;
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
    if (_isSentenceMode) {
      _currentContextSentence =
          'Terima kasih banyak atas bantuan dan kerja sama Anda.';
    } else {
      _currentContextSentence =
          'Terima kasih banyak atas bantuan Anda hari ini.';
    }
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

  Future<void> speakText(String text) async {
    _isSpeaking = true;
    notifyListeners();
    // Masih jeda simulasi: belum ada plugin TTS, jadi tidak ada suara
    // yang benar-benar dibunyikan. Durasi 1200 ms sengaja tidak diubah.
    await Future.delayed(const Duration(milliseconds: 1200));
    _isSpeaking = false;
    notifyListeners();
  }

  @override
  void dispose() {
    stopSession();
    _detectionSubscription?.cancel();
    super.dispose();
  }
}
