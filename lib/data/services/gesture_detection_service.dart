import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/models/prediction.dart';
import '../../domain/models/sign.dart';

/// Koordinat titik sendi landmark tangan MediaPipe (21 titik).
class HandLandmark {
  final double x;
  final double y;
  final double? z;

  const HandLandmark(this.x, this.y, [this.z]);
}

/// Data kerangka tangan hasil inferensi frame kamera offline.
class HandSkeletonData {
  final List<HandLandmark> landmarks;
  final bool isRightHand;
  final double confidence;
  final Rect boundingBox;
  final String? directionalHint;

  const HandSkeletonData({
    required this.landmarks,
    required this.isRightHand,
    required this.confidence,
    required this.boundingBox,
    this.directionalHint,
  });

  /// 21 Pasang koneksi tulang standar (wrist, knuckles, fingers)
  static const List<List<int>> connections = [
    // Palm & wrist
    [0, 1], [1, 2], [2, 3], [3, 4], // Thumb
    [0, 5], [5, 6], [6, 7], [7, 8], // Index
    [0, 9], [9, 10], [10, 11], [11, 12], // Middle
    [0, 13], [13, 14], [14, 15], [15, 16], // Ring
    [0, 17], [17, 18], [18, 19], [19, 20], // Pinky
    // Palm base bridge
    [5, 9], [9, 13], [13, 17],
  ];

  /// Titik ujung jari (Fingertips)
  static const List<int> fingertips = [4, 8, 12, 16, 20];

  /// Titik buku jari (Knuckles)
  static const List<int> knuckles = [1, 5, 9, 13, 17];
}

/// Status kontrol kamera & deteksi AI
class CameraDetectionState {
  final bool isCameraInitialized;
  final bool isFrontCamera;
  final bool isFlashOn;
  final bool isAudioPromptEnabled;
  final int fps;
  final HandSkeletonData? currentSkeleton;
  final Prediction? latestPrediction;
  final double matchPercentage;
  final bool isGestureMatched;
  final String feedbackMessage;
  final String comparisonDetail;

  const CameraDetectionState({
    this.isCameraInitialized = false,
    this.isFrontCamera = true,
    this.isFlashOn = false,
    this.isAudioPromptEnabled = true,
    this.fps = 30,
    this.currentSkeleton,
    this.latestPrediction,
    this.matchPercentage = 0.0,
    this.isGestureMatched = false,
    this.feedbackMessage = 'Arahkan tangan ke dalam kotak panduan',
    this.comparisonDetail = 'Mendeteksi posisi tangan...',
  });

  CameraDetectionState copyWith({
    bool? isCameraInitialized,
    bool? isFrontCamera,
    bool? isFlashOn,
    bool? isAudioPromptEnabled,
    int? fps,
    HandSkeletonData? currentSkeleton,
    Prediction? latestPrediction,
    double? matchPercentage,
    bool? isGestureMatched,
    String? feedbackMessage,
    String? comparisonDetail,
  }) {
    return CameraDetectionState(
      isCameraInitialized: isCameraInitialized ?? this.isCameraInitialized,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      isFlashOn: isFlashOn ?? this.isFlashOn,
      isAudioPromptEnabled: isAudioPromptEnabled ?? this.isAudioPromptEnabled,
      fps: fps ?? this.fps,
      currentSkeleton: currentSkeleton ?? this.currentSkeleton,
      latestPrediction: latestPrediction ?? this.latestPrediction,
      matchPercentage: matchPercentage ?? this.matchPercentage,
      isGestureMatched: isGestureMatched ?? this.isGestureMatched,
      feedbackMessage: feedbackMessage ?? this.feedbackMessage,
      comparisonDetail: comparisonDetail ?? this.comparisonDetail,
    );
  }
}

/// Layanan deteksi isyarat AI offline untuk latihan kamera & penerjemah.
/// Mendukung inferensi lokal tanpa koneksi cloud/internet.
///
/// PENTING — MODE SIMULASI:
/// Saat ini layanan ini TIDAK membaca tangan asli dari kamera.
/// _processFrameSimulation membuat kerangka tangan dari rumus matematika
/// dan nilai cocok naik sendiri sampai lewat batas.
/// Deteksi asli butuh model MediaPipe/TFLite dan data latih gerakan BISINDO.
/// Lihat docs/BISINDO_REFERENCE.md untuk dataset publik yang bisa dipakai.
/// Jangan anggap nilai cocok di layar sebagai hasil deteksi asli.
class GestureDetectionService extends ChangeNotifier {
  CameraDetectionState _state = const CameraDetectionState();
  Timer? _detectionTimer;
  double _timeTicker = 0.0;
  Sign? _targetSign;

  CameraDetectionState get state => _state;
  Sign? get targetSign => _targetSign;

  /// True karena layanan ini masih mode simulasi, bukan deteksi asli.
  /// Lihat komentar di atas class GestureDetectionService.
  bool get isSimulationMode => true;

  /// Memulai pipeline deteksi kamera offline dengan target isyarat BISINDO tertentu
  void startDetection({Sign? target}) {
    _targetSign = target;
    _state = _state.copyWith(
      isCameraInitialized: true,
      fps: 30,
      feedbackMessage: 'Mendeteksi posisi tangan...',
      comparisonDetail: 'Posisikan tangan sejajar dagu',
    );
    notifyListeners();

    _detectionTimer?.cancel();
    _detectionTimer = Timer.periodic(const Duration(milliseconds: 66), (timer) {
      _processFrameSimulation();
    });
  }

  /// Menghentikan pipeline kamera & deteksi
  void stopDetection() {
    _detectionTimer?.cancel();
    _detectionTimer = null;
    _state = _state.copyWith(
      isCameraInitialized: false,
      currentSkeleton: null,
      isGestureMatched: false,
      matchPercentage: 0.0,
    );
    notifyListeners();
  }

  /// Toggle lampu kilat kamera
  void toggleFlash() {
    _state = _state.copyWith(isFlashOn: !_state.isFlashOn);
    notifyListeners();
  }

  /// Toggle kamera depan / belakang
  void switchCamera() {
    _state = _state.copyWith(isFrontCamera: !_state.isFrontCamera);
    notifyListeners();
  }

  /// Toggle panduan audio suara
  void toggleAudioPrompt() {
    _state = _state.copyWith(isAudioPromptEnabled: !_state.isAudioPromptEnabled);
    notifyListeners();
  }

  /// Mengatur ulang target latihan isyarat
  void setTargetSign(Sign sign) {
    _targetSign = sign;
    _state = _state.copyWith(
      matchPercentage: 0.0,
      isGestureMatched: false,
      feedbackMessage: 'Lakukan isyarat: ${sign.label}',
      comparisonDetail: 'Posisikan tangan sesuai panduan',
    );
    notifyListeners();
  }

  /// SIMULASI: bukan pemrosesan frame kamera asli.
  /// Membuat kerangka tangan dari rumus dan menaikkan nilai cocok sendiri.
  /// Jangan dipakai sebagai bukti deteksi tangan asli.
  void _processFrameSimulation() {
    _timeTicker += 0.08;

    // Gerakan halus koordinat tangan (wrist di ~ (0.5, 0.76))
    final offsetX = math.sin(_timeTicker * 1.5) * 0.015;
    final offsetY = math.cos(_timeTicker * 1.2) * 0.02;

    final wrist = HandLandmark(0.50 + offsetX, 0.76 + offsetY);
    final landmarks = <HandLandmark>[wrist];

    // Buat 20 koordinat landmark lanjutan secara matematis anatomis telapak tangan
    const fingerAngles = [-0.55, -0.22, 0.0, 0.22, 0.45];
    for (int f = 0; f < 5; f++) {
      final angle = fingerAngles[f];
      final baseLen = 0.08;
      final knuckleX = wrist.x + math.sin(angle) * baseLen;
      final knuckleY = wrist.y - math.cos(angle) * baseLen;
      landmarks.add(HandLandmark(knuckleX, knuckleY));

      final mid1X = knuckleX + math.sin(angle) * 0.055;
      final mid1Y = knuckleY - math.cos(angle) * 0.055;
      landmarks.add(HandLandmark(mid1X, mid1Y));

      final mid2X = mid1X + math.sin(angle) * 0.045;
      final mid2Y = mid1Y - math.cos(angle) * 0.045;
      landmarks.add(HandLandmark(mid2X, mid2Y));

      final tipX = mid2X + math.sin(angle) * 0.04;
      final tipY = mid2Y - math.cos(angle) * 0.04;
      landmarks.add(HandLandmark(tipX, tipY));
    }

    final targetLabel = _targetSign?.label ?? 'TERIMA KASIH';
    final progressFactor = math.min(1.0, _timeTicker / 3.0);
    final baseMatch = 0.65 + (progressFactor * 0.27);
    final match = math.min(0.95, baseMatch + math.sin(_timeTicker * 2) * 0.03);

    final isMatched = match >= 0.88;

    _state = _state.copyWith(
      fps: 30,
      currentSkeleton: HandSkeletonData(
        landmarks: landmarks,
        isRightHand: true,
        confidence: match,
        boundingBox: const Rect.fromLTWH(0.2, 0.25, 0.6, 0.55),
        directionalHint: isMatched ? null : 'Ayunkan ke depan',
      ),
      matchPercentage: match,
      isGestureMatched: isMatched,
      latestPrediction: Prediction(
        label: targetLabel,
        confidence: match,
        waktu: DateTime.now(),
      ),
      feedbackMessage: isMatched
          ? '[SIMULASI] Bagus! Gestur tepat (simulasi)'
          : 'Mode simulasi: model MediaPipe belum terpasang, nilai ini bukan hasil baca tangan asli.',
      comparisonDetail: isMatched
          ? '[SIMULASI] Nilai cocok naik sendiri dari rumus, bukan dari tangan asli. Lihat docs/BISINDO_REFERENCE.md.'
          : 'Mode simulasi • Tangan terbuka penuh • Kemiringan 15° (simulasi)',
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _detectionTimer?.cancel();
    super.dispose();
  }
}
