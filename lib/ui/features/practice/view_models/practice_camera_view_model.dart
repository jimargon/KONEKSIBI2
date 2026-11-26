import 'package:flutter/foundation.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/lesson.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/domain/models/sign.dart';

/// ViewModel untuk Layar 7: Latihan Kamera Interaktif
class PracticeCameraViewModel extends ChangeNotifier {
  final GestureDetectionService gestureDetectionService;
  final LessonRepository lessonRepository;
  final LocalStorageService localStorageService;
  final UserRepository? userRepository;

  final Lesson lesson;
  int _currentSignIndex = 0;
  final List<SignEvaluationItem> _evaluationHistory = [];
  final Stopwatch _sessionStopwatch = Stopwatch();

  PracticeCameraViewModel({
    required this.gestureDetectionService,
    required this.lessonRepository,
    required this.localStorageService,
    required this.lesson,
    this.userRepository,
    int initialSignIndex = 0,
  }) : _currentSignIndex = initialSignIndex {
    gestureDetectionService.addListener(_onDetectionStateChanged);
  }

  int get currentSignIndex => _currentSignIndex;
  int get totalSigns => lesson.signs.isNotEmpty ? lesson.signs.length : 1;

  Sign get currentSign {
    if (lesson.signs.isNotEmpty && _currentSignIndex < lesson.signs.length) {
      return lesson.signs[_currentSignIndex];
    }
    return const Sign(
      id: 'default_sign',
      label: 'TERIMA KASIH',
      gambarUrl: '',
      deskripsiGerakan: 'Sentuh area dagu dengan ujung jari, lalu ayunkan telapak ke depan.',
    );
  }

  CameraDetectionState get detectionState => gestureDetectionService.state;

  bool get isBookmarked => localStorageService.isSignBookmarked(currentSign.id);

  bool get hasNext => _currentSignIndex < totalSigns - 1;
  bool get hasPrevious => _currentSignIndex > 0;

  void _onDetectionStateChanged() {
    notifyListeners();
  }

  /// Memulai sesi latihan dan deteksi kamera
  void startSession() {
    _sessionStopwatch.reset();
    _sessionStopwatch.start();
    gestureDetectionService.startDetection(target: currentSign);
  }

  /// Menghentikan sesi deteksi
  void stopSession() {
    _sessionStopwatch.stop();
    gestureDetectionService.stopDetection();
  }

  /// Toggle simpan bookmark untuk kata yang sedang dilatih
  Future<void> toggleBookmark() async {
    await localStorageService.toggleBookmarkSign(currentSign.id);
    notifyListeners();
  }

  /// Beralih ke gerakan isyarat berikutnya
  void nextSign() {
    final isMatch = detectionState.isGestureMatched;
    final accuracy = detectionState.matchPercentage;

    _evaluationHistory.add(
      SignEvaluationItem(
        signId: currentSign.id,
        signLabel: currentSign.label,
        category: lesson.kategori,
        userAnswer: currentSign.label,
        correctAnswer: currentSign.label,
        isCorrect: isMatch || accuracy >= 0.75,
        accuracy: accuracy,
        feedback: detectionState.comparisonDetail,
        thumbnailUrl: currentSign.gambarUrl,
      ),
    );

    if (hasNext) {
      _currentSignIndex++;
      gestureDetectionService.setTargetSign(currentSign);
      notifyListeners();
    }
  }

  /// Mengulangi deteksi gerakan yang sedang aktif
  void retryCurrentSign() {
    gestureDetectionService.setTargetSign(currentSign);
  }

  /// Toggle kontrol kamera
  void toggleFlash() => gestureDetectionService.toggleFlash();
  void switchCamera() => gestureDetectionService.switchCamera();
  void toggleAudio() => gestureDetectionService.toggleAudioPrompt();

  /// Menghasilkan rekapitulasi evaluasi sesi latihan lengkap untuk Layar 8
  PracticeEvaluation generateEvaluationResult() {
    stopSession();

    if (_evaluationHistory.length < totalSigns) {
      final isMatch = detectionState.isGestureMatched;
      final accuracy = detectionState.matchPercentage;
      _evaluationHistory.add(
        SignEvaluationItem(
          signId: currentSign.id,
          signLabel: currentSign.label,
          category: lesson.kategori,
          userAnswer: currentSign.label,
          correctAnswer: currentSign.label,
          isCorrect: isMatch || accuracy >= 0.75,
          accuracy: accuracy,
          feedback: detectionState.comparisonDetail,
          thumbnailUrl: currentSign.gambarUrl,
        ),
      );
    }

    final List<SignEvaluationItem> allItems;
    if (_evaluationHistory.isNotEmpty) {
      final seen = <String>{};
      allItems = _evaluationHistory
          .where((e) => seen.add(e.signId))
          .toList();
    } else {
      allItems = const [
        SignEvaluationItem(
          signId: 's_halo',
          signLabel: 'Halo / Hai',
          category: 'Salam Harian',
          userAnswer: 'Halo / Hai',
          correctAnswer: 'Halo / Hai',
          isCorrect: true,
          accuracy: 0.94,
          feedback: 'Posisi telapak tangan stabil',
        ),
        SignEvaluationItem(
          signId: 's_samalama',
          signLabel: 'Sama-sama',
          category: 'Percakapan Sopan',
          userAnswer: 'Maaf',
          correctAnswer: 'Sama-sama',
          isCorrect: false,
          accuracy: 0.62,
          feedback: 'Akurasi telapak: 62% • Perlu ulangan',
        ),
        SignEvaluationItem(
          signId: 's_tolong',
          signLabel: 'Tolong',
          category: 'Permintaan',
          userAnswer: 'Tolong',
          correctAnswer: 'Tolong',
          isCorrect: true,
          accuracy: 0.91,
          feedback: 'Artikulasi jari sangat baik',
        ),
        SignEvaluationItem(
          signId: 's_maaf',
          signLabel: 'Permisi / Maaf',
          category: 'Etika Dasar',
          userAnswer: 'Silakan',
          correctAnswer: 'Permisi / Maaf',
          isCorrect: false,
          accuracy: 0.58,
          feedback: 'Arah sapuan salah',
        ),
      ];
    }

    final correctCount = allItems.where((e) => e.isCorrect).length;
    final needsImpCount = allItems.length - correctCount;
    final totalSec = _sessionStopwatch.elapsed.inSeconds > 0
        ? _sessionStopwatch.elapsed.inSeconds
        : 165;
    final totalXp = 25 * correctCount + 10;

    if (userRepository != null) {
      final user = localStorageService.getUser();
      if (user != null) {
        userRepository!.recordStudyTime(
          userId: user.id,
          durationSeconds: totalSec,
          xpEarned: totalXp,
        );
        for (final item in allItems) {
          userRepository!.recordPracticeHistory(
            userId: user.id,
            tipe: 'camera_gesture',
            signId: item.signId,
            akurasi: item.accuracy,
            statusSukses: item.isCorrect,
            xpEarned: item.isCorrect ? 25 : 0,
          );
        }
      }
    }

    return PracticeEvaluation(
      id: 'eval_${DateTime.now().millisecondsSinceEpoch}',
      lessonId: lesson.id,
      lessonTitle: lesson.judul,
      score: correctCount,
      totalQuestions: allItems.length,
      xpGained: totalXp,
      streakDays: 6,
      durationSeconds: totalSec,
      correctCount: correctCount,
      needsImprovementCount: needsImpCount,
      aiPrecision: 85,
      aiRecommendation:
          'Latih kembali gestur dua tangan pada kata "Sama-sama" di kamera pintar agar sinkronisasi telapak lebih optimal.',
      recommendationSign: 'Sama-sama',
      items: allItems,
    );
  }

  @override
  void dispose() {
    stopSession();
    gestureDetectionService.removeListener(_onDetectionStateChanged);
    super.dispose();
  }
}
