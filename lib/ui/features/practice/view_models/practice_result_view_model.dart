import 'package:flutter/foundation.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';

/// ViewModel untuk Layar 8: Hasil Evaluasi Praktik & Ringkasan Skor
class PracticeResultViewModel extends ChangeNotifier {
  final PracticeEvaluation evaluation;
  final LessonRepository lessonRepository;
  final LocalStorageService localStorageService;

  bool _isSaved = false;
  bool get isSaved => _isSaved;

  PracticeResultViewModel({
    required this.evaluation,
    required this.lessonRepository,
    required this.localStorageService,
  }) {
    _persistProgress();
  }

  Future<void> _persistProgress() async {
    try {
      if (evaluation.accuracyPercentage >= 70.0) {
        await lessonRepository.markLessonCompleted(evaluation.lessonId);
      }
      _isSaved = true;
      notifyListeners();
    } catch (_) {}
  }
}

