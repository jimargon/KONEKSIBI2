import 'package:flutter/material.dart';
import 'package:isyarat/data/models/sign_dto.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/quiz_question.dart';

class QuizViewModel extends ChangeNotifier {
  static const int initialLives = 3;

  List<QuizQuestion> _questions;
  int _currentIndex = 0;
  int? _selectedOptionIndex;
  bool _isAnswerChecked = false;
  int _lives = initialLives;
  int _correctCount = 0;
  int _wrongCount = 0;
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

  /// Soal bisa dijawab hanya kalau isyaratnya punya gambar/video ATAU
  /// deskripsi yang bisa dipakai sebagai soal. Soal yang isyaratnya tidak
  /// punya keduanya (mis. Angka 6 dan 9: tanpa foto/video dan deskripsinya
  /// cuma "Perlu validasi...") tidak ditanyakan — menebak buta bukan kuis.
  static bool _isAnswerable(QuizQuestion q) =>
      (q.visualAssetUrl?.isNotEmpty ?? false) ||
      (q.videoAssetUrl?.isNotEmpty ?? false) ||
      (q.signDescription?.isNotEmpty ?? false);

  /// Soal yang isyaratnya bergerak: sapaan (kata/frasa) dan huruf
  /// J/Z. Selain itu huruf/angka diam, foto cukup.
  static bool _soalBergerak(String signWord, String? kategori) {
    final w = signWord.trim().toUpperCase();
    if (w == 'J' || w == 'Z') return true;
    if (w.length > 1) return true;
    final k = (kategori ?? '').toLowerCase();
    return k.contains('sapaan') || k.contains('percakapan');
  }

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
      final bergerak = _soalBergerak(q.signWord, sign.kategori);
      // Video TERIMA_KASIH.webm berisi tulisan "Terima kasih" di
      // gambarnya (dicek dari bingkai video 21 Des 2026), sama
      // seperti fotonya: tidak dipakai di kuis.
      final video = bergerak &&
              (sign.videoUrl ?? '').isNotEmpty &&
              !_isLeakyQuizImage(sign.videoUrl!)
          ? sign.videoUrl
          : null;
      final fallbackImage = video != null ||
              sign.gambarUrl.isEmpty ||
              _isLeakyQuizImage(sign.gambarUrl)
          ? null
          : sign.gambarUrl;
      return QuizQuestion(
        id: q.id,
        prompt: q.prompt,
        signWord: q.signWord,
        signCategory: q.signCategory,
        gestureDirectionHint: q.gestureDirectionHint,
        visualAssetUrl: video != null
            ? null
            : (q.visualAssetUrl == null || q.visualAssetUrl!.isEmpty)
                ? fallbackImage
                : q.visualAssetUrl,
        videoAssetUrl: video,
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
    bool chapterQuiz = false,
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
        // Buang soal yang tidak bisa dijawab. Jangan karang deskripsi
        // baru untuk isyarat yang belum tervalidasi (mis. Angka 6, 9
        // dan frasa "Di dekat pelipis"). Satu soal per isyarat: soal
        // kedua yang menanyakan isyarat yang sama dibuang (lihat
        // _deduplicateBySign) — kalau bank tidak cukup untuk N isyarat
        // berbeda, jumlah soal berkurang secara jujur (mis. kuis harian
        // jadi 6 soal berbeda) daripada mengulang isyarat yang sama.
        //
        // KUIS BAB murni soal bab itu (keputusan Azis 17 Desember
        // 2026): soal bab yang terbuang TIDAK diganti soal bab lain,
        // jadi kuis Angka yang soalnya belum layak tinggal 1 soal
        // angka — jujur apa adanya, bukan 1 angka + 4 soal bab lain
        // seperti sebelumnya. Soal pengganti dari bank soal hanya
        // untuk kuis harian (chapterQuiz false), yang memang
        // campuran semua kategori. Bila soal bab yang layak habis,
        // layar kuis menampilkan keadaan kosong yang sudah ada.
        final answerable =
            _deduplicateBySign(questions.where(_isAnswerable).toList());
        final usedSignWords = answerable
            .map((q) => q.signWord.trim().toUpperCase())
            .toSet();
        final dropped = questions.length - answerable.length;
        if (dropped > 0 && !chapterQuiz) {
          final usedIds = answerable.map((q) => q.id).toSet();
          final allRows = await supabase.getQuizQuestions();
          // Modul yang sama dulu, baru modul lain.
          final orderedRows = <Map<String, dynamic>>[
            ...allRows.where(
              (r) =>
                  lessonId != null &&
                  r['id_modul']?.toString() == lessonId,
            ),
            ...allRows.where(
              (r) =>
                  lessonId == null ||
                  r['id_modul']?.toString() != lessonId,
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
        // Batas 5 soal per sesi (keputusan Azis 18 Desember 2026):
        // semua kuis — bab Abjad/Angka/Sapaan dan kuis harian —
        // mengambil 5 soal acak dari soal layak yang tersedia, supaya
        // sesi tidak kepanjangan (kuis harian sempat 22 soal). Bila
        // soal layak kurang dari 5, tampilkan semuanya apa adanya.
        vm._questions = answerable.take(5).toList();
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
  static bool _isLeakyQuizImage(String url) {
    final u = url.trim().toLowerCase();
    return u.endsWith('terima_kasih.jpg') ||
        u.endsWith('terima_kasih.webm') ||
        u.endsWith('terima_kasih.mp4');
  }

  /// Deskripsi dari tabel isyarat: yang masih "Perlu validasi" bukan
  /// deskripsi gerakan, jadi dianggap tidak ada (soal menampilkan
  /// "Gambar & deskripsi belum tersedia" dengan jujur).
  static String? _cleanDescription(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    if (t.toLowerCase().startsWith('perlu validasi')) return null;
    return t;
  }

  /// Satu baris soal_kuis -> satu QuizQuestion.
  /// pilihan_jawaban di database adalah array JSON, contoh:
  /// ["Selamat Pagi", "Maaf", "Terima Kasih", "Halo"].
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
      id: (row['id_soal'] ?? row['id'])?.toString() ?? '',
      prompt: row['pertanyaan']?.toString() ?? '',
      // Kata isyarat yang ditanyakan = jawaban benarnya (misalnya
      // "TERIMA KASIH"). Tabel soal_kuis tidak punya kolom kata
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
  int get correctCount => _correctCount;
  int get wrongCount => _wrongCount;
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
    // Jangan beri tahu pendengar dua kali untuk pilihan yang sama:
    // ketukan pada kartu pilihan bisa sampai lewat dua jalur
    // (InkWell dan Listener di quiz_view.dart) — memilih pilihan yang
    // sama tidak perlu membangun ulang layar dua kali.
    if (_selectedOptionIndex == index) return;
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

  void restartQuiz() {
    _currentIndex = 0;
    _selectedOptionIndex = null;
    _isAnswerChecked = false;
    _lives = initialLives;
    _correctCount = 0;
    _wrongCount = 0;
    _userAnswers.clear();
    notifyListeners();
  }
}
