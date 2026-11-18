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
    required this.options,
    required this.correctOptionIndex,
    required this.explanation,
    this.audioPronunciationDuration = '0:02',
  });
}
