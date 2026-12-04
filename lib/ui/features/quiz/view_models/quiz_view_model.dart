import 'package:flutter/material.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/quiz_question.dart';

class QuizViewModel extends ChangeNotifier {
  /// Jawaban benar = 10 XP (diputuskan Azis, 4 Des 2026).
  /// Kuis 5 soal, semua benar = 50 XP. Bukan 100 XP seperti sebelumnya.
  static const int xpPerCorrect = 10;
  static const int initialLives = 3;

  List<QuizQuestion> _questions;
  int _currentIndex = 0;
  int? _selectedOptionIndex;
  bool _isAnswerChecked = false;
  int _lives = initialLives;
  int _earnedXp = 0;
  int _correctCount = 0;
  int _wrongCount = 0;
  bool _isPlayingAudio = false;
  final Map<int, int> _userAnswers = {};
  bool _isLoading = true;
  bool _hasQuestions = false;
  final DateTime _startedAt = DateTime.now();

  /// Durasi kuis sebenarnya (detik), sejak kuis dibuka.
  int get elapsedSeconds => DateTime.now().difference(_startedAt).inSeconds;

  QuizViewModel({List<QuizQuestion>? questions})
      : _questions = questions ?? const [] {
    if (_questions.isNotEmpty) {
      _isLoading = false;
      _hasQuestions = true;
    }
  }

  /// Muat soal dari bank soal di database (tabel quiz_questions).
  /// Satu bank soal dipakai kuis modul dan kuis harian, supaya tidak
  /// ada lagi 5 soal yang sama diulang di dua tempat.
  /// Kalau lessonId (UUID modul) diberikan, ambil soal modul itu;
  /// kalau tidak, ambil dari kolom modul ('Abjad'/'Angka'/'Sapaan').
  /// Kalau database kosong/offline, kuis menampilkan keadaan kosong —
  /// tidak ada lagi soal bawaan (hardcoded) di aplikasi.
  static Future<QuizViewModel> fromDatabase({
    SupabaseService? supabase,
    String? lessonId,
    String? modul,
  }) async {
    final vm = QuizViewModel();
    if (supabase != null) {
      try {
        final rows = await supabase.getQuizQuestions(
          lessonId: lessonId,
          modul: modul,
        );
        vm._questions = rows.map(_fromRow).toList();
      } catch (_) {
        vm._questions = const [];
      }
    }
    vm._hasQuestions = vm._questions.isNotEmpty;
    vm._isLoading = false;
    vm.notifyListeners();
    return vm;
  }

  /// Satu baris quiz_questions -> satu QuizQuestion.
  /// pilihan_jawaban di database adalah array JSON, contoh:
  /// ["Tolong", "Maaf", "Terima Kasih", "Sama-sama"].
  /// jawaban_benar adalah teks jawaban yang benar, bukan nomor.
  static QuizQuestion _fromRow(Map<String, dynamic> row) {
    final rawOptions = row['pilihan_jawaban'];
    final optionTexts = <String>[];
    if (rawOptions is List) {
      for (final o in rawOptions) {
        optionTexts.add(o.toString());
      }
    }
    final correctText = row['jawaban_benar']?.toString() ?? '';
    var correctIndex = optionTexts.indexWhere((t) => t == correctText);
    if (correctIndex < 0) correctIndex = 0;
    final imageUrl = row['gambar_url']?.toString();
    return QuizQuestion(
      id: row['id']?.toString() ?? '',
      prompt: row['pertanyaan']?.toString() ?? '',
      // Kata isyarat yang ditanyakan = jawaban benarnya (misalnya
      // "TERIMA KASIH"). Tabel quiz_questions tidak punya kolom kata
      // terpisah, jadi jawaban benar dipakai sebagai label isyarat.
      signWord: correctText,
      signCategory: null,
      gestureDirectionHint: null,
      visualAssetUrl: imageUrl,
      options: [
        for (var i = 0; i < optionTexts.length; i++)
          QuizOption(id: String.fromCharCode(97 + i), text: optionTexts[i]),
      ],
      correctOptionIndex: correctIndex,
      explanation: row['penjelasan']?.toString() ?? '',
      audioPronunciationDuration: null,
    );
  }

  List<QuizQuestion> get questions => _questions;
  bool get isLoading => _isLoading;
  bool get hasQuestions => _hasQuestions;
  int get currentIndex => _currentIndex;
  QuizQuestion get currentQuestion => _questions[_currentIndex];
  int? get selectedOptionIndex => _selectedOptionIndex;
  bool get isAnswerChecked => _isAnswerChecked;
  int get lives => _lives;
  int get earnedXp => _earnedXp;
  int get correctCount => _correctCount;
  int get wrongCount => _wrongCount;
  bool get isPlayingAudio => _isPlayingAudio;
  Map<int, int> get userAnswers => Map.unmodifiable(_userAnswers);
  int? getUserAnswer(int questionIndex) => _userAnswers[questionIndex];

  bool get isLastQuestion => _currentIndex == _questions.length - 1;
  bool get isGameOver => _lives <= 0;
  bool get isCurrentCorrect =>
      _selectedOptionIndex != null &&
      _selectedOptionIndex == currentQuestion.correctOptionIndex;

  double get progressPercentage =>
      _questions.isEmpty ? 0.0 : (_currentIndex + 1) / _questions.length;

  void selectOption(int index) {
    if (_isAnswerChecked) return;
    _selectedOptionIndex = index;
    _userAnswers[_currentIndex] = index;
    notifyListeners();
  }

  void checkAnswer() {
    if (_selectedOptionIndex == null || _isAnswerChecked) return;
    _isAnswerChecked = true;
    _userAnswers[_currentIndex] = _selectedOptionIndex!;

    if (isCurrentCorrect) {
      _correctCount++;
      _earnedXp = _correctCount * xpPerCorrect;
    } else {
      _wrongCount++;
      if (_lives > 0) _lives--;
    }

    notifyListeners();
  }

  void nextQuestion() {
    if (!isLastQuestion && !isGameOver) {
      _currentIndex++;
      _selectedOptionIndex = null;
      _isAnswerChecked = false;
      notifyListeners();
    }
  }

  Future<void> playAudio() async {
    _isPlayingAudio = true;
    notifyListeners();
    // Masih jeda simulasi: belum ada plugin audio, jadi tidak ada suara
    // yang benar-benar diputar. Durasi 1500 ms sengaja tidak diubah.
    await Future.delayed(const Duration(milliseconds: 1500));
    _isPlayingAudio = false;
    notifyListeners();
  }

  void restartQuiz() {
    _currentIndex = 0;
    _selectedOptionIndex = null;
    _isAnswerChecked = false;
    _lives = initialLives;
    _earnedXp = 0;
    _correctCount = 0;
    _wrongCount = 0;
    _userAnswers.clear();
    notifyListeners();
  }
}
