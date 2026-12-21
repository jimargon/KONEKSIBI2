class QuizOption {
  final String id;
  final String text;

  const QuizOption({
    required this.id,
    required this.text,
  });
}

class QuizQuestion {
  final String id;
  final String prompt;
  final String signWord;
  final String? signCategory;
  final String? gestureDirectionHint;
  final String? visualAssetUrl;
  /// Video isyarat soal. Dipakai soal sapaan dan huruf bergerak
  /// J/Z (keputusan Azis 21 Des 2026: yang bergerak pakai video,
  /// huruf/angka diam boleh foto).
  final String? videoAssetUrl;
  /// Deskripsi gerakan isyarat yang ditanyakan, dari tabel signs
  /// (dipakai kalau soal tidak punya gambar/video, supaya soal tetap
  /// bisa dijawab dari deskripsi). Null kalau tidak ada deskripsi.
  final String? signDescription;
  final List<QuizOption> options;
  final int correctOptionIndex;
  final String explanation;
  final String? audioPronunciationDuration;

  const QuizQuestion({
    required this.id,
    required this.prompt,
    required this.signWord,
    this.signCategory = 'BISINDO • 1 Tangan',
    this.gestureDirectionHint = 'Arah: Dagu ke Depan',
    this.visualAssetUrl,
    this.videoAssetUrl,
    this.signDescription,
    required this.options,
    required this.correctOptionIndex,
    required this.explanation,
    this.audioPronunciationDuration = '0:02',
  });
}
