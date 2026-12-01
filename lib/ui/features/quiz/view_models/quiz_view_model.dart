import 'package:flutter/material.dart';
import 'package:isyarat/domain/models/quiz_question.dart';

class QuizViewModel extends ChangeNotifier {
  static const int xpPerCorrect = 20;
  static const int initialLives = 3;

  final List<QuizQuestion> _questions;
  int _currentIndex = 0;
  int? _selectedOptionIndex;
  bool _isAnswerChecked = false;
  int _lives = initialLives;
  int _earnedXp = 0;
  int _correctCount = 0;
  int _wrongCount = 0;
  bool _isPlayingAudio = false;
  final Map<int, int> _userAnswers = {};

  QuizViewModel({List<QuizQuestion>? questions})
      : _questions = questions ?? _defaultQuestions;

  /// Soal bawaan (hardcoded) — 5 soal, 3 nyawa, 20 XP per jawaban benar.
  /// Soal-soal ini belum dimuat dari database/pelajaran, jadi kalau isi
  /// pelajaran berubah, soal di sini tidak ikut berubah otomatis.
  /// Catatan validasi: q1 TERIMA KASIH, q2 MAAF, q3 HALO, dan q5 TOLONG
  /// sesuai dengan deskripsi di docs/BISINDO_REFERENCE.md.
  /// q4 BAGUS ("ibu jari dan telunjuk membentuk lingkaran") belum
  /// terverifikasi sebagai isyarat BAGUS dalam BISINDO — jangan anggap
  /// deskripsi itu sudah pasti benar sebelum dicek ke pengajar Tuli.
  static final List<QuizQuestion> _defaultQuestions = [
    const QuizQuestion(
      id: 'q1',
      prompt: 'Apa arti dari gerakan isyarat tangan di bawah ini?',
      signWord: 'TERIMA KASIH',
      signCategory: 'BISINDO • 1 Tangan',
      gestureDirectionHint: 'Arah: Dagu ke Depan',
      options: [
        QuizOption(id: 'a', text: 'Tolong'),
        QuizOption(id: 'b', text: 'Maaf'),
        QuizOption(id: 'c', text: 'Terima Kasih'),
        QuizOption(id: 'd', text: 'Sama-sama'),
      ],
      correctOptionIndex: 2,
      explanation:
          'Gerakan menyentuh dagu dengan ujung jari lalu digerakkan ke depan melambangkan rasa terima kasih dalam BISINDO.',
      audioPronunciationDuration: '0:02',
    ),
    const QuizQuestion(
      id: 'q2',
      prompt: 'Gerakan kedua telapak tangan menempel di depan dada merupakan isyarat untuk...',
      signWord: 'MAAF',
      signCategory: 'BISINDO • 2 Tangan',
      gestureDirectionHint: 'Posisi: Dada & Kepala Sedikit Menunduk',
      options: [
        QuizOption(id: 'a', text: 'Halo'),
        QuizOption(id: 'b', text: 'Maaf'),
        QuizOption(id: 'c', text: 'Permisi'),
        QuizOption(id: 'd', text: 'Sampai Jumpa'),
      ],
      correctOptionIndex: 1,
      explanation:
          'Dalam BISINDO, merapatkan kedua telapak tangan di depan dada dengan ekspresi santun melambangkan permohonan maaf.',
      audioPronunciationDuration: '0:02',
    ),
    const QuizQuestion(
      id: 'q3',
      prompt: 'Isyarat melambaikan satu telapak tangan terbuka ke kanan dan ke kiri melambangkan...',
      signWord: 'HALO',
      signCategory: 'BISINDO • 1 Tangan',
      gestureDirectionHint: 'Arah: Ayunan Setinggi Bahu',
      options: [
        QuizOption(id: 'a', text: 'Halo / Hai'),
        QuizOption(id: 'b', text: 'Selamat Tinggal'),
        QuizOption(id: 'c', text: 'Tidak Mau'),
        QuizOption(id: 'd', text: 'Siapa'),
      ],
      correctOptionIndex: 0,
      explanation:
          'Lambaian telapak tangan terbuka setinggi bahu adalah sapaan ramah "Halo" dalam BISINDO.',
      audioPronunciationDuration: '0:01',
    ),
    const QuizQuestion(
      id: 'q4',
      prompt: 'Gerakan menyatukan ujung ibu jari dan telunjuk membentuk lingkaran melambangkan kata...',
      signWord: 'BAGUS',
      signCategory: 'BISINDO • 1 Tangan',
      gestureDirectionHint: 'Bentuk: Melingkar Tegak',
      options: [
        QuizOption(id: 'a', text: 'Buruk'),
        QuizOption(id: 'b', text: 'Bagus / Baik'),
        QuizOption(id: 'c', text: 'Cukup'),
        QuizOption(id: 'd', text: 'Banyak'),
      ],
      correctOptionIndex: 1,
      explanation:
          'Isyarat ini menunjukkan apresiasi positif atau konfirmasi kondisi baik dalam percakapan BISINDO.',
      audioPronunciationDuration: '0:02',
    ),
    const QuizQuestion(
      id: 'q5',
      prompt: 'Isyarat menengadahkan kedua telapak tangan ke atas lalu digerakkan ke depan bermakna...',
      signWord: 'TOLONG',
      signCategory: 'BISINDO • 2 Tangan',
      gestureDirectionHint: 'Arah: Terbuka ke Depan',
      options: [
        QuizOption(id: 'a', text: 'Tolong / Minta Bantuan'),
        QuizOption(id: 'b', text: 'Mengapa'),
        QuizOption(id: 'c', text: 'Kapan'),
        QuizOption(id: 'd', text: 'Berapa'),
      ],
      correctOptionIndex: 0,
      explanation:
          'Menengadahkan kedua telapak tangan secara santun merupakan gestur meminta bantuan (Tolong) dalam BISINDO.',
      audioPronunciationDuration: '0:02',
    ),
  ];

  List<QuizQuestion> get questions => _questions;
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
    // audioPronunciationDuration di tiap soal ('0:01' / '0:02') hanya teks.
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
