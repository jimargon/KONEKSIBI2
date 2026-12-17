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
      // Progres per isyarat (17 Desember 2026): latihan kamera yang
      // lulus menandai isyarat yang dilatih saja selesai, bukan
      // seluruh modul. Isyarat dikenali dari item evaluasi pertama
      // yang benar; kalau tidak ketemu, tidak ada yang ditandai.
      // Hasil KUIS tidak pernah menandai apa pun (keputusan Azis
      // 17 Desember 2026): persen modul catatan materi yang sudah
      // dipelajari, kuis hanya pengujian — layar hasil ini dipakai
      // bersama, jadi asalnya dibedakan lewat evaluation.source.
      if (evaluation.source == PracticeEvaluationSource.cameraPractice &&
          evaluation.accuracyPercentage >= 70.0) {
        final lesson =
            await lessonRepository.getLessonById(evaluation.lessonId);
        if (lesson != null) {
          for (final item in evaluation.items.where((i) => i.isCorrect)) {
            final matches = lesson.signs.where(
              (s) =>
                  s.id == item.signId ||
                  s.label.toUpperCase() == item.signLabel.toUpperCase(),
            );
            if (matches.isNotEmpty) {
              await lessonRepository.markSignCompleted(
                lesson: lesson,
                sign: matches.first,
              );
              break;
            }
          }
        }
      }
      _isSaved = true;
      notifyListeners();
    } catch (_) {}
  }
}

