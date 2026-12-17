/// Item evaluasi per kata isyarat pada sesi latihan kamera
class SignEvaluationItem {
  final String signId;
  final String signLabel;
  final String category;
  final String userAnswer;
  final String correctAnswer;
  final bool isCorrect;
  final double accuracy;
  final String feedback;
  final String? thumbnailUrl;

  const SignEvaluationItem({
    required this.signId,
    required this.signLabel,
    required this.category,
    required this.userAnswer,
    required this.correctAnswer,
    required this.isCorrect,
    required this.accuracy,
    required this.feedback,
    this.thumbnailUrl,
  });
}

/// Asal hasil yang ditampilkan layar hasil bersama (PracticeResultView).
/// Dibedakan eksplisit (17 Desember 2026, keputusan Azis) supaya
/// hasil KUIS tidak ikut menandai isyarat selesai / menaikkan persen
/// modul — tanda selesai dari layar hasil hanya untuk latihan
/// kamera yang lulus.
enum PracticeEvaluationSource { quiz, cameraPractice }

/// Rekapitulasi hasil evaluasi praktik kamera & deteksi AI (Layar 8)
class PracticeEvaluation {
  final String id;
  final PracticeEvaluationSource source;
  final String lessonId;
  final String lessonTitle;
  final int score;
  final int totalQuestions;
  final int durationSeconds;
  final int correctCount;
  final int needsImprovementCount;
  final int aiPrecision;
  final String aiRecommendation;
  final String recommendationSign;
  final List<SignEvaluationItem> items;
  const PracticeEvaluation({
    required this.id,
    required this.source,
    required this.lessonId,
    required this.lessonTitle,
    required this.score,
    required this.totalQuestions,
    required this.durationSeconds,
    required this.correctCount,
    required this.needsImprovementCount,
    required this.aiPrecision,
    required this.aiRecommendation,
    required this.recommendationSign,
    required this.items,
  });

  double get accuracyPercentage {
    if (totalQuestions <= 0) return 0.0;
    final count = (correctCount >= 0 && correctCount <= totalQuestions && (score > totalQuestions || score == correctCount))
        ? correctCount
        : (score <= totalQuestions ? score : ((score / 100.0) * totalQuestions).round());
    final pct = (count / totalQuestions) * 100.0;
    return pct.clamp(0.0, 100.0);
  }

  String get durationString {
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;
    return '${minutes}m ${seconds}d';
  }
}

