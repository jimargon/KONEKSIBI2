import 'package:flutter/material.dart';
import 'package:isyarat/data/models/sign_dto.dart';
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

  /// True kalau kuis ini pengulangan kuis harian di hari yang sama
  /// (latihan): skor tetap dihitung, tapi XP 0. Ditentukan saat kuis
  /// dimuat dari riwayat hasil kuis hari ini (lihat fromDatabase).
  bool _isPractice = false;

  /// Apakah kuis ini latihan (pengulangan kuis harian hari ini).
  bool get isPractice => _isPractice;

  /// Durasi kuis sebenarnya (detik), sejak kuis dibuka.
  int get elapsedSeconds => DateTime.now().difference(_startedAt).inSeconds;

  QuizViewModel({List<QuizQuestion>? questions})
      : _questions = questions ?? const [] {
    if (_questions.isNotEmpty) {
      _isLoading = false;
      _hasQuestions = true;
    }
  }

  /// Soal bisa dijawab hanya kalau isyaratnya punya gambar/video ATAU
  /// deskripsi yang bisa dipakai sebagai soal. Soal yang isyaratnya tidak
  /// punya keduanya (mis. Angka 6 dan 9: tanpa foto/video dan deskripsinya
  /// cuma "Perlu validasi...") tidak ditanyakan — menebak buta bukan kuis.
  static bool _isAnswerable(QuizQuestion q) =>
      (q.visualAssetUrl?.isNotEmpty ?? false) ||
      (q.signDescription?.isNotEmpty ?? false);

  /// Mengisi gambar/deskripsi soal dari tabel signs kalau soal tidak punya
  /// gambar sendiri: tanpa ini, soal "Tebak Isyarat Ini" hanya
  /// menampilkan ikon tangan dan tidak bisa dijawab dari gambar.
  /// Gambar soal tetap diutamakan kalau ada di quiz_questions.
  static List<QuizQuestion> _enrichWithSigns(
    List<QuizQuestion> questions,
    Map<String, SignDto> byLabel,
  ) {
    return questions.map((q) {
      final sign = byLabel[q.signWord.trim().toUpperCase()];
      if (sign == null) return q;
      // Gambar TERIMA_KASIH.jpg TIDAK dipakai sebagai gambar
      // kuis: file itu satu frame dari video yang berisi tulisan
      // "Terima kasih", jadi jawabannya ketahuan sebelum memilih.
      // Soal TERIMA KASIH jadi memakai placeholder deskripsi
      // saja. File yang sama tetap dipakai di detail Kamus
      // (di sana labelnya memang ditampilkan).
      final fallbackImage =
          sign.gambarUrl.isEmpty || _isLeakyQuizImage(sign.gambarUrl)
              ? null
              : sign.gambarUrl;
      return QuizQuestion(
        id: q.id,
        prompt: q.prompt,
        signWord: q.signWord,
        signCategory: q.signCategory,
        gestureDirectionHint: q.gestureDirectionHint,
        visualAssetUrl: (q.visualAssetUrl == null ||
                q.visualAssetUrl!.isEmpty)
            ? fallbackImage
            : q.visualAssetUrl,
        signDescription: _cleanDescription(sign.deskripsiGerakan),
        options: q.options,
        correctOptionIndex: q.correctOptionIndex,
        explanation: q.explanation,
        audioPronunciationDuration: q.audioPronunciationDuration,
      );
    }).toList();
  }

  /// Satu soal per isyarat: buang soal kedua dan seterusnya yang
  /// menanyakan isyarat yang sama (bandingkan signWord yang
  /// dinormalisasi). Sebelumnya dedup hanya memakai ID baris soal,
  /// padahal seed punya 3 baris berbeda untuk HALO dan 3 untuk TERIMA
  /// KASIH — semuanya lolos dedup dan kuis harian jadi berisi HALO ×3
  /// dan TERIMA KASIH ×3. Urutan pertama yang menang dipertahankan.
  static List<QuizQuestion> _deduplicateBySign(
    List<QuizQuestion> questions,
  ) {
    final seen = <String>{};
    return questions.where((q) {
      return seen.add(q.signWord.trim().toUpperCase());
    }).toList();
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
    // True kalau yang dibuka kuis harian (bukan kuis modul): dipakai
    // untuk mendeteksi pengulangan latihan sejak kuis dimuat.
    bool isDailyQuiz = false,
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
    if (supabase != null && vm._questions.isNotEmpty) {
      try {
        final signs = await supabase.getSigns();
        final byLabel = <String, SignDto>{};
        for (final s in signs) {
          byLabel[s.label.trim().toUpperCase()] = s;
        }
        final questions = _enrichWithSigns(vm._questions, byLabel);
        // Buang soal yang tidak bisa dijawab, lalu ganti dengan soal lain
        // yang punya konten. Isi pengganti diambil dari modul yang sama
        // dulu, baru dari bank soal lain. Jangan karang deskripsi baru
        // untuk isyarat yang belum tervalidasi (mis. Angka 6, 9 dan
        // frasa "Di dekat pelipis"). Satu soal per isyarat: soal kedua
        // yang menanyakan isyarat yang sama dibuang (lihat
        // _deduplicateBySign) — kalau bank tidak cukup untuk N isyarat
        // berbeda, jumlah soal berkurang secara jujur (mis. kuis harian
        // jadi 6 soal berbeda) daripada mengulang isyarat yang sama.
        final answerable =
            _deduplicateBySign(questions.where(_isAnswerable).toList());
        final usedSignWords = answerable
            .map((q) => q.signWord.trim().toUpperCase())
            .toSet();
        final dropped = questions.length - answerable.length;
        if (dropped > 0) {
          final usedIds = answerable.map((q) => q.id).toSet();
          final allRows = await supabase.getQuizQuestions();
          // Modul yang sama dulu, baru modul lain.
          final orderedRows = <Map<String, dynamic>>[
            ...allRows.where(
              (r) =>
                  lessonId != null &&
                  r['lesson_id']?.toString() == lessonId,
            ),
            ...allRows.where(
              (r) =>
                  lessonId == null ||
                  r['lesson_id']?.toString() != lessonId,
            ),
          ];
          final replacements = _enrichWithSigns(
            orderedRows.map(_fromRow).toList(),
            byLabel,
          )
              .where(
                (q) =>
                    _isAnswerable(q) &&
                    !usedIds.contains(q.id) &&
                    !usedSignWords
                        .contains(q.signWord.trim().toUpperCase()),
              )
              .take(dropped)
              .toList();
          answerable.addAll(replacements);
        }
        // Acak urutan akhir supaya soal tidak selalu berpola sama tiap
        // kali kuis dibuka — sebelumnya urutan soal = urutan baris DB.
        answerable.shuffle();
        vm._questions = answerable;
      } catch (_) {}
    }
    // Kuis harian: apakah ini pengulangan di hari yang sama (latihan)?
    // Dicek di sini (saat kuis dimuat), bukan di akhir, supaya pill XP
    // di atas sudah benar sejak soal pertama: latihan tidak menambah
    // XP (ronde 10 — sebelumnya pill terus menambah +10 XP per jawaban
    // benar sampai +60 XP padahal latihan memberi 0 XP). Pengecekan
    // di akhir kuis (_finishQuiz) tetap ada sebagai pengaman.
    if (isDailyQuiz && supabase != null) {
      try {
        final prior = await supabase.getQuizResults();
        final now = DateTime.now();
        vm._isPractice = prior.any((r) {
          if (r.quizId != 'daily_quiz_1' &&
              r.lessonId != 'daily_quiz_1') {
            return false;
          }
          final when = DateTime.tryParse(r.waktu);
          if (when == null) return false;
          final local = when.toLocal();
          return local.year == now.year &&
              local.month == now.month &&
              local.day == now.day;
        });
      } catch (_) {}
    }
    vm._hasQuestions = vm._questions.isNotEmpty;
    vm._isLoading = false;
    vm.notifyListeners();
    return vm;
  }

  /// Gambar kuis yang membocorkan jawaban: TERIMA_KASIH.jpg adalah
  /// satu frame dari video sumber yang berisi tulisan "Terima kasih"
  /// (bukan foto isyarat bersih seperti foto A-Z), jadi tidak boleh
  /// dipakai sebagai petunjuk soal kuis.
  static bool _isLeakyQuizImage(String url) =>
      url.trim().toLowerCase().endsWith('terima_kasih.jpg');

  /// Deskripsi dari tabel signs: yang masih "Perlu validasi" bukan
  /// deskripsi gerakan, jadi dianggap tidak ada (soal menampilkan
  /// "Gambar & deskripsi belum tersedia" dengan jujur).
  static String? _cleanDescription(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    if (t.toLowerCase().startsWith('perlu validasi')) return null;
    return t;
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
    final rawImageUrl = row['gambar_url']?.toString();
    final imageUrl =
        rawImageUrl == null || _isLeakyQuizImage(rawImageUrl)
            ? null
            : rawImageUrl;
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
      // Latihan (pengulangan kuis harian) tidak menambah XP: pill di
      // atas tetap menampilkan "Latihan" supaya tidak menyesatkan
      // (ronde 10). Skor benar tetap dihitung untuk layar hasil.
      if (!_isPractice) {
        _earnedXp = _correctCount * xpPerCorrect;
      }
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
