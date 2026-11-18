class TranslationHistoryItem {
  final String id;
  final String word;
  final String contextSentence;
  final double confidence;
  final DateTime timestamp;
  final String? audioUrl;

  const TranslationHistoryItem({
    required this.id,
    required this.word,
    required this.contextSentence,
    required this.confidence,
    required this.timestamp,
    this.audioUrl,
  });
}
