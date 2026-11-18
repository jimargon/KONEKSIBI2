/// Model Domain QuizResult / Hasil Kuis (PRD Isyarat Bagian 10)
class QuizResult {
  final String id;
  final String lessonId;
  final int skor;
  final int totalSoal;
  final DateTime waktu;

  const QuizResult({
    required this.id,
    required this.lessonId,
    required this.skor,
    required this.totalSoal,
    required this.waktu,
  });

  double get persentase {
    if (totalSoal <= 0) return 0.0;
    final pct = (skor <= totalSoal)
        ? (skor / totalSoal) * 100.0
        : skor.toDouble();
    return pct.clamp(0.0, 100.0);
  }
  bool get isPassed => persentase >= 70.0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QuizResult && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

