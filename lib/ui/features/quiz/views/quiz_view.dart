import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/models/lesson_dto.dart';
import 'package:isyarat/data/models/quiz_result_dto.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/profile_sync.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/study_session_tracker.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/domain/models/quiz_question.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/primary_button.dart';
import 'package:isyarat/ui/features/practice/views/practice_result_view.dart';
import 'package:isyarat/ui/features/quiz/view_models/quiz_view_model.dart';

/// Perilaku scroll kuis: klik mouse TIDAK BOLEH dianggap awal geseran.
///
/// Akar masalah ketukan yang tertelan (ronde 11): kartu pilihan ada di
/// dalam SingleChildScrollView. Di Web, recognizer geser (drag) scroll
/// dan recognizer ketuk (tap) kartu pilihan berebut pointer yang sama —
/// kalau pointer bergerak sedikit saja saat klik, geseran menang dan
/// ketukan pilihan hilang (pilihan tidak terpilih). Akibat berantainya:
/// "Periksa Jawaban" diketuk padahal belum ada pilihan → hanya tampil
/// petunjuk, jadi tercatat "butuh 2 ketukan". Dengan perilaku ini,
/// mouse tidak bisa memulai geseran (roda mouse tetap bisa menggulir;
/// jari di layar sentuh tetap bisa menggeser seperti biasa), jadi
/// setiap klik mouse di kartu pilihan adalah ketukan bersih. Tombol
/// aksi di bawah TIDAK ada di dalam area scroll, jadi ketukannya tidak
/// pernah berebut dengan geseran — untuk ketukan tombol, yang diduga
/// menelan adalah frame gambar yang baru selesai dimuat di tengah kuis
/// (lihat precache di _loadQuestions dan gaplessPlayback di bawah);
/// mekanisme pastinya tidak bisa dibuktikan dari kode saja, jadi
/// perbaikan ini menghilangkan dua pemicu yang paling mungkin.
class _QuizScrollBehavior extends MaterialScrollBehavior {
  const _QuizScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

class QuizView extends StatefulWidget {
  final String chapterTitle;
  final String lessonId;
  final QuizViewModel? viewModel;

  const QuizView({
    super.key,
    this.chapterTitle = 'Kuis',
    this.lessonId = '',
    this.viewModel,
  });

  @override
  State<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends State<QuizView> {
  QuizViewModel? _vm;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _vm = widget.viewModel;
      return;
    }
    _loadQuestions();
  }

  /// Muat soal dari bank soal di database (tabel quiz_questions).
  /// lessonId berupa UUID modul -> soal modul itu saja.
  /// Kuis harian (lessonId bukan UUID) -> semua soal dari bank soal.
  Future<void> _loadQuestions() async {
    SupabaseService? supabase;
    try {
      supabase = context.read<SupabaseService>();
    } catch (_) {}
    final isModuleId = widget.lessonId.contains('-');
    final vm = await QuizViewModel.fromDatabase(
      supabase: supabase,
      lessonId: isModuleId ? widget.lessonId : null,
      // Kuis harian (lessonId 'daily_quiz_1', bukan UUID) dibuka
      // tanpa lessonId supaya soalnya dari bank soal — tapi tandai
      // sebagai kuis harian supaya view model bisa mendeteksi
      // pengulangan latihan sejak kuis dimuat (ronde 10).
      isDailyQuiz: widget.lessonId == 'daily_quiz_1',
    );
    if (mounted) {
      setState(() => _vm = vm);
      // Gambar soal dimuat dulu semuanya (precache) supaya saat soal
      // berganti tidak ada lagi gambar yang baru mulai diunduh dan
      // didekode di tengah kuis. Di browser yang lambat, gambar yang
      // selesai dimuat tepat di tengah ketukan membuat frame tambahan
      // dan ketukan itu bisa hilang — dan di kuis modul SEMUA soal
      // punya gambar (di kuis harian hanya separuh), jadi kuis modul
      // paling sering kena. Kalau satu gambar gagal dimuat, abaikan
      // saja (soal tetap tampil placeholder saat dibuka).
      for (final q in vm.questions) {
        final url = q.visualAssetUrl;
        if (url == null || url.isEmpty) continue;
        unawaited(
          precacheImage(NetworkImage(url), context).then(
            (_) {},
            onError: (_) {},
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm ?? QuizViewModel();
    return ChangeNotifierProvider<QuizViewModel>.value(
      value: vm,
      child: _QuizContent(
        chapterTitle: widget.chapterTitle,
        lessonId: widget.lessonId,
      ),
    );
  }
}

class _QuizContent extends StatefulWidget {
  final String chapterTitle;
  final String lessonId;

  const _QuizContent({required this.chapterTitle, required this.lessonId});

  @override
  State<_QuizContent> createState() => _QuizContentState();
}

class _QuizContentState extends State<_QuizContent> {
  /// True selama hasil kuis sedang disimpan. Tombol hasil dikunci
  /// selama ini supaya tidak bisa diketuk dua kali (ketukan ganda
  /// membuat dua penulisan XP yang saling menimpa).
  bool _isFinishing = false;

  /// True setelah tombol "Periksa Jawaban" diketuk tanpa ada pilihan:
  /// petunjuk "Pilih jawaban dulu yuk!" tampil sebagai teks inline DI
  /// ATAS tombol (bukan SnackBar — lihat komentar di area tombol
  /// bawah kenapa SnackBar dihapus). Hilang begitu jawaban dipilih
  /// atau soal dijawab / berganti.
  bool _showNoAnswerHint = false;

  /// Selesai kuis: simpan hasil ke database (quiz_results), tambah XP
  /// (10 XP per jawaban benar), dan catat hari belajar + streak
  /// (aturan hari berturut-turut, dari Supabase).
  /// Selesai kuis: simpan hasil ke database, tambah XP, catat streak,
  /// buka lencana, simpan progres modul — lalu BERI TAHU semua layar
  /// (Profil, Belajar, Beranda) supaya angkanya langsung berubah tanpa
  /// perlu pindah halaman atau login ulang.
  ///
  /// Setiap langkah punya try/catch sendiri: sebelumnya satu try/catch
  /// besar membuat satu langkah gagal ikut menggagalkan lencana dan
  /// progres. Tombol hasil juga dikunci selama menyimpan.
  /// Selesai kuis: langsung pindah ke layar hasil dengan XP/streak
  /// yang dihitung lokal, lalu simpan ke Supabase DI BELAKANG LAYAR
  /// (tanpa await). Sebelumnya semua simpan (~20-25 kali bolak-balik
  /// berurutan ke database) ditunggu dulu sebelum pindah, sehingga
  /// layar hasil baru muncul setelah "Menyimpan hasil..." ~15 detik.
  ///
  /// Urutan baru:
  /// 1. SATU batch baca paralel (profil + lencana yang dimiliki +
  ///    riwayat kuis + progres + pelajaran) untuk menghitung XP,
  ///    streak, persen modul, dan lencana baru secara lokal.
  /// 2. Langsung pindah ke layar hasil dengan angka lokal itu.
  /// 3. Simpan (XP, hasil kuis, lencana, progres modul) jalan di
  ///    belakang layar; kegagalan dicatat di log. Layar Profil /
  ///    Belajar / Beranda memuat ulang dari database setelah simpan
  ///    selesai, jadi angka di sana selalu angka yang benar-benar
  ///    tersimpan — bukan perkiraan.
  ///
  /// Catatan jujur: karena simpan jalan setelah pindah layar, tanda
  /// "XP belum tersimpan" di layar hasil tidak bisa lagi menunggu
  /// hasil simpan — layar hasil memakai xpSaved: true (optimistis).
  /// Kalau simpan di belakang gagal, log mencatatnya dan Profil /
  /// Belajar tetap menampilkan angka lama yang benar.
  Future<void> _finishQuiz(BuildContext context, QuizViewModel vm) async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);

    SupabaseService? supabase;
    try {
      supabase = context.read<SupabaseService>();
    } catch (_) {}
    LessonRepository? lessonRepo;
    try {
      lessonRepo = context.read<LessonRepository>();
    } catch (_) {}
    UserRepository? userRepo;
    try {
      userRepo = context.read<UserRepository>();
    } catch (_) {}
    LocalStorageService? storage;
    try {
      storage = context.read<LocalStorageService>();
    } catch (_) {}

    // Nilai lokal untuk layar hasil (dihitung dari satu batch baca).
    final rawEarnedXp = vm.earnedXp;
    final correctCount = vm.correctCount;
    final wrongCount = vm.wrongCount;
    final totalSoal = vm.questions.length;
    final elapsedSeconds = vm.elapsedSeconds;
    int localStreak = 0;
    final predictedBadges = <String>[];
    // Apakah kuis harian ini pengulangan di hari yang sama (latihan,
    // bukan pengerjaan pertama hari ini)? Diisi dari batch di bawah.
    bool isDailyPracticeRepeat = false;

    if (supabase != null) {
      try {
        final batch = await Future.wait([
          supabase.getProfile(),
          supabase.getUserBadgeNames(),
          supabase.getQuizResults(),
          supabase.getUserProgress(),
          supabase.getLessons(),
        ]);
        final before = batch[0] as Map<String, dynamic>?;
        final ownedBadges = batch[1] as Set<String>;
        final priorResults = batch[2] as List<QuizResultDto>;
        // Kuis harian sudah dikerjakan hari ini? priorResults belum
        // berisi kuis yang baru selesai ini, jadi cocok untuk
        // mendeteksi pengulangan hari ini.
        if (widget.lessonId == 'daily_quiz_1') {
          final now = DateTime.now();
          isDailyPracticeRepeat = priorResults.any((r) {
            // Kuis harian dikenali dari quiz_id (lihat SupabaseService:
            // lesson_id hasil kuis harian adalah UUID baris lesson
            // "Kuis Harian", quiz_id-nya 'daily_quiz_1').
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
        }
        final priorProgress =
            batch[3] as Map<String, Map<String, dynamic>>;
        final lessons = batch[4] as List<LessonDto>;

        // Streak lokal dari tanggal belajar terakhir di profil
        // (aturan yang sama dengan recordStudyDay di Supabase).
        final progres = before?['progres'] is Map
            ? Map<String, dynamic>.from(before!['progres'] as Map)
            : <String, dynamic>{};
        final lastStr = progres['last_study_date']?.toString();
        final last = lastStr == null ? null : DateTime.tryParse(lastStr);
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final lastDay =
            last == null ? null : DateTime(last.year, last.month, last.day);
        final oldStreak =
            int.tryParse(before?['streak']?.toString() ?? '0') ?? 0;
        if (lastDay == null || today.difference(lastDay).inDays > 1) {
          localStreak = 1;
        } else if (today.difference(lastDay).inDays == 1) {
          localStreak = oldStreak + 1;
        } else {
          localStreak = oldStreak;
        }
        // Persen modul + prediksi lencana BARU dari data batch.
        // Hanya ditebak kalau batch berhasil — kalau batch gagal,
        // jangan menebak supaya tidak mengklaim lencana yang
        // sebenarnya sudah pernah didapat.
        String? lessonKategori;
        var localDone = false;
        if (widget.lessonId.contains('-') && totalSoal > 0) {
          final scorePercent =
              ((correctCount / totalSoal) * 100).round();
          final oldRow = priorProgress[widget.lessonId];
          final oldPercent = (oldRow?['persen'] as num?)?.toInt() ?? 0;
          final newPercent =
              scorePercent > oldPercent ? scorePercent : oldPercent;
          localDone = (oldRow?['selesai'] == true) || newPercent >= 100;
          for (final l in lessons) {
            if (l.id.toString() == widget.lessonId) {
              lessonKategori = l.kategori;
              break;
            }
          }
        }
        if (priorResults.isEmpty &&
            !ownedBadges.contains('Kuis Pertama')) {
          predictedBadges.add('Kuis Pertama');
        }
        if (totalSoal > 0 &&
            correctCount == totalSoal &&
            !ownedBadges.contains('Kuis Sempurna')) {
          predictedBadges.add('Kuis Sempurna');
        }
        final anyFinished =
            priorProgress.values.any((r) => r['selesai'] == true) ||
            localDone;
        if (anyFinished) {
          if (!ownedBadges.contains('Modul Pertama Selesai')) {
            predictedBadges.add('Modul Pertama Selesai');
          }
          if (!ownedBadges.contains('Langkah Perdana')) {
            predictedBadges.add('Langkah Perdana');
          }
        }
        const badgeByKategori = {
          'Abjad': 'Pelajar Abjad',
          'Angka': 'Pelajar Angka',
          'Percakapan': 'Penyapa Ramah',
          'Sapaan': 'Penyapa Ramah',
        };
        final moduleBadge = lessonKategori == null
            ? null
            : badgeByKategori[lessonKategori];
        if (localDone &&
            moduleBadge != null &&
            !ownedBadges.contains(moduleBadge)) {
          predictedBadges.add(moduleBadge);
        }
      } catch (e) {
        debugPrint('Persiapan hasil kuis gagal, pakai nilai lokal saja: $e');
      }
    }

    // Kuis harian: hanya pengerjaan PERTAMA hari ini yang dapat XP
    // (ronde 8). Pengulangan di hari yang sama adalah latihan: skor
    // tetap tersimpan dan streak tetap berjalan (recordStudyDay tetap
    // dipanggil, tambah_xp(0) tetap mencatat hari belajar), tapi XP 0
    // — supaya kuis harian tidak bisa diulang-ulang untuk menaikkan
    // XP. Aturan ini juga ditulis di kartu kuis harian ("Latihan
    // Lagi") dan di layar hasil.
    final earnedXp = isDailyPracticeRepeat ? 0 : rawEarnedXp;

    // Waktu belajar kuis ini dicatat lewat penghitung sesi
    // (StudySessionTracker) yang sudah berjalan sejak pengguna masuk — flush
    // dulu supaya detik kuis tercatat sekarang juga, bukan menunggu tick
    // 30 detik berikutnya. Langkah 5 di _saveQuizInBackground dihapus supaya
    // detik kuis tidak dihitung dua kali; kalau tracker belum jalan,
    // langkah 5 tetap jalan sebagai cadangan (studyTimeRecorded == false).
    var studyTimeRecorded = false;
    try {
      studyTimeRecorded = await context.read<StudySessionTracker>().flush();
    } catch (_) {}

    // Simpan di belakang layar (jangan ditunggu): layar hasil
    // langsung muncul di bawah. Nilai yang disimpan dihitung ulang
    // dari database di dalam sana, jadi tidak bergantung pada
    // prediksi lokal di atas.
    unawaited(
      _saveQuizInBackground(
        supabase: supabase,
        lessonRepo: lessonRepo,
        userRepo: userRepo,
        storage: storage,
        lessonId: widget.lessonId,
        earnedXp: earnedXp,
        correctCount: correctCount,
        wrongCount: wrongCount,
        totalSoal: totalSoal,
        elapsedSeconds: elapsedSeconds,
        studyTimeRecorded: studyTimeRecorded,
        // Teruskan status latihan: pengulangan tidak menyimpan baris
        // hasil kuis baru (lihat langkah 2 di bawah) supaya tidak
        // membuat item notifikasi kedua yang identik.
        isDailyPracticeRepeat: isDailyPracticeRepeat,
      ),
    );
    if (!mounted) return;

    final scorePercentage = totalSoal == 0
        ? 0
        : ((correctCount / totalSoal) * 100).round();

    // Rekomendasi isyarat: isyarat dari soal pertama yang dijawab salah
    // di kuis ini (bukan lagi 'TERIMA KASIH' yang tetap untuk semua kuis).
    String recommendationSign = '';
    for (var i = 0; i < vm.questions.length; i++) {
      final answer = vm.getUserAnswer(i);
      if (answer == null || answer != vm.questions[i].correctOptionIndex) {
        recommendationSign = vm.questions[i].signWord;
        break;
      }
    }
    recommendationSign = recommendationSign.isEmpty && vm.questions.isNotEmpty
        ? vm.questions.last.signWord
        : recommendationSign;

    final evaluation = PracticeEvaluation(
      id: 'eval_quiz_${DateTime.now().millisecondsSinceEpoch}',
      lessonId: widget.lessonId,
      lessonTitle: 'Kuis ${widget.chapterTitle}',
      score: correctCount,
      totalQuestions: totalSoal,
      xpGained: earnedXp,
      streakDays: localStreak,
      durationSeconds: elapsedSeconds,
      correctCount: correctCount,
      needsImprovementCount: wrongCount,
      aiPrecision: scorePercentage,
      aiRecommendation: scorePercentage >= 70
          ? 'Pemahaman kosakata BISINDO Anda sangat solid! Anda siap lanjut ke materi tingkat berikutnya.'
          : 'Perbanyak latihan bentuk tangan dan ritme gerakan untuk memperkuat akurasi pengenalan.',
      recommendationSign: recommendationSign,
      newBadges: predictedBadges,
      xpSaved: true,
      isPracticeRepeat: isDailyPracticeRepeat,
      items: vm.questions.asMap().entries.map((entry) {
        final idx = entry.key;
        final q = entry.value;
        final chosenOptionIdx = vm.getUserAnswer(idx);
        final hasAnswered =
            chosenOptionIdx != null &&
            chosenOptionIdx >= 0 &&
            chosenOptionIdx < q.options.length;
        final isCorrect =
            hasAnswered && chosenOptionIdx == q.correctOptionIndex;
        final userAnswerText = hasAnswered
            ? q.options[chosenOptionIdx].text
            : 'Tidak dijawab';
        final correctAnswerText = q.options[q.correctOptionIndex].text;

        return SignEvaluationItem(
          signId: q.id,
          signLabel: q.signWord,
          category: q.signCategory ?? 'BISINDO',
          userAnswer: userAnswerText,
          correctAnswer: correctAnswerText,
          isCorrect: isCorrect,
          accuracy: isCorrect ? 1.0 : 0.0,
          feedback: isCorrect
              ? 'Jawaban tepat: $correctAnswerText. ${q.explanation}'
              : 'Jawaban Anda: $userAnswerText. Kunci jawaban: $correctAnswerText. ${q.explanation}',
        );
      }).toList(),
    );

    // Matikan dulu spinner "Menyiapkan hasil..." dan beri satu frame waktu
    // supaya teksnya hilang sebelum transisi — sebelumnya teks loading sempat
    // bertumpuk di atas soal selama ~1-2 detik saat pindah layar.
    if (mounted) {
      setState(() => _isFinishing = false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => PracticeResultView(evaluation: evaluation),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  /// Simpan hasil kuis ke Supabase DI BELAKANG LAYAR (dipanggil tanpa
  /// await dari _finishQuiz, setelah pindah ke layar hasil). Semua
  /// nilai dihitung ulang dari database di dalam sini (bukan dari
  /// prediksi lokal), dan setiap langkah punya try/catch sendiri +
  /// log supaya satu langkah gagal tidak menggagalkan yang lain dan
  /// tidak diam-diam. Setelah selesai, semua layar diberi tahu
  /// (ProfileSync) supaya angkanya dimuat ulang dari database.
  /// Fungsi ini tidak memakai BuildContext / mounted — aman jalan
  /// setelah halaman kuis ditinggalkan.
  static Future<void> _saveQuizInBackground({
    required SupabaseService? supabase,
    required LessonRepository? lessonRepo,
    required UserRepository? userRepo,
    required LocalStorageService? storage,
    required String lessonId,
    required int earnedXp,
    required int correctCount,
    required int wrongCount,
    required int totalSoal,
    required int elapsedSeconds,
    bool studyTimeRecorded = false,
    // True kalau kuis ini pengulangan latihan kuis harian (bukan
    // pengerjaan pertama hari ini).
    bool isDailyPracticeRepeat = false,
  }) async {
    if (supabase == null) return;

    // 1. XP + streak (satu panggilan RPC atomik di dalamnya).
    try {
      await supabase.recordStudyDay(xpToAdd: earnedXp);
    } catch (e) {
      debugPrint('Simpan XP kuis di belakang layar gagal: $e');
    }

    // Beri tahu layar lebih awal: streak dan XP sudah tersimpan di
    // langkah 1, jadi Beranda tidak perlu menunggu seluruh rantai
    // (simpan hasil, lencana, progres, sinkronisasi lencana) selesai
    // sebelum memuat ulang dari Supabase. Sebelumnya notifyChanged()
    // baru dipanggil di akhir rantai, sehingga Beranda sempat
    // menampilkan streak lama (1 Hari) padahal hasil kuis dan Profil
    // sudah 2 Hari. Pemberitahuan akhir di langkah 6 tetap ada.
    ProfileSync.notifyChanged();

    // 2. Hasil kuis + lencana kuis, paralel (tidak saling tergantung).
    await Future.wait([
      () async {
        // Pengulangan latihan TIDAK menyimpan baris hasil kuis baru
        // (ronde 10): lembar notifikasi membuat satu item per baris
        // quiz_results, jadi baris latihan tampil sebagai item
        // "Kuis Harian" kedua yang identik dengan item kuis asli.
        // Baris pengerjaan pertama hari ini sudah mewakili kuis
        // harian hari ini (kartu Beranda + template "Kuis Harian
        // Selesai" membacanya). Streak tetap dicatat (langkah 1,
        // recordStudyDay) dan skor latihan tetap tampil di layar
        // hasil (dihitung lokal di _finishQuiz).
        if (isDailyPracticeRepeat) return;
        try {
          await supabase.saveQuizResult(
            QuizResultDto(
              id: '',
              lessonId: lessonId,
              skor: correctCount,
              totalSoal: totalSoal,
              waktu: DateTime.now().toIso8601String(),
              jawabanBenar: correctCount,
              jawabanSalah: wrongCount,
              quizId: lessonId.isEmpty ? null : lessonId,
            ),
          );
        } catch (e) {
          debugPrint('Simpan hasil kuis di belakang layar gagal: $e');
        }
      }(),
      () async {
        try {
          await supabase.awardBadge('Kuis Pertama');
        } catch (e) {
          debugPrint('Lencana Kuis Pertama gagal: $e');
        }
      }(),
      () async {
        try {
          if (totalSoal > 0 && correctCount == totalSoal) {
            await supabase.awardBadge('Kuis Sempurna');
          }
        } catch (e) {
          debugPrint('Lencana Kuis Sempurna gagal: $e');
        }
      }(),
    ]);

    // 3. Progres modul: nilai kuis ini jadi persen modulnya
    // (jawaban benar / total soal). Hanya untuk kuis modul
    // (lessonId berupa UUID); kuis harian tidak punya modul.
    // Nilai lama yang lebih tinggi tidak diturunkan.
    if (lessonId.contains('-') && totalSoal > 0) {
      try {
        final scorePercent = ((correctCount / totalSoal) * 100).round();
        final existing = await supabase.getUserProgress();
        final oldRow = existing[lessonId];
        final oldPercent = (oldRow?['persen'] as num?)?.toInt() ?? 0;
        final alreadyDone = oldRow?['selesai'] == true;
        final newPercent =
            scorePercent > oldPercent ? scorePercent : oldPercent;
        await supabase.saveUserProgress(
          lessonId: lessonId,
          persen: newPercent,
          selesai: alreadyDone || newPercent >= 100,
        );
        if (newPercent >= 100) {
          try {
            await storage?.markLessonCompleted(lessonId);
          } catch (_) {}
        }
      } catch (e) {
        debugPrint('Simpan progres modul di belakang layar gagal: $e');
      }
    }

    // 4. Lencana yang syaratnya sudah terpenuhi tapi belum tercatat
    //    (misalnya modul sudah 100% dari sebelum perbaikan ini,
    //    termasuk 'Langkah Perdana').
    try {
      await supabase.syncEarnedBadges();
    } catch (e) {
      debugPrint('Sinkronisasi lencana di belakang layar gagal: $e');
    }

    // 5. Waktu belajar lokal — SUDAH dicatat oleh StudySessionTracker
    //    (flush berkala 30 detik + flush di _finishQuiz). Langkah ini hanya
    //    jalan kalau tracker belum jalan (mis. kuis dibuka di luar
    //    MainShellView), supaya detik kuis tidak dihitung dua kali.
    if (!studyTimeRecorded) {
      try {
        final user = storage?.getUser();
        if (user != null && userRepo != null) {
          await userRepo.recordStudyTime(
            userId: user.id,
            durationSeconds: elapsedSeconds,
            xpEarned: earnedXp,
          );
        }
      } catch (e) {
        debugPrint('Simpan waktu belajar lokal gagal: $e');
      }
    }

    // 6. Beri tahu semua layar: Profil, Belajar, dan Beranda
    //    memuat ulang dari Supabase sekarang juga.
    try {
      lessonRepo?.invalidateProgress(lessonId);
    } catch (_) {}
    ProfileSync.notifyChanged();
  }

  void _confirmExit(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Kuis?'),
        content: const Text(
          'Kemajuan kuis sesi ini tidak akan tersimpan jika Anda keluar sekarang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Lanjutkan Kuis'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text(
              'Keluar',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuizViewModel>();

    if (vm.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(widget.chapterTitle, style: AppTypography.headlineMd),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (!vm.hasQuestions) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(widget.chapterTitle, style: AppTypography.headlineMd),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Belum ada soal kuis untuk modul ini di database.\n'
              'Soal kuis ditambahkan lewat tabel quiz_questions.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final q = vm.currentQuestion;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => _confirmExit(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kuis Pemahaman',
              style: AppTypography.headlineMd,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              widget.chapterTitle,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          // Lives / Hearts
          Tooltip(
            message: 'Sisa ${vm.lives} kesempatan • Salah -1 kesempatan',
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Row(
                      children: [
                        Icon(Icons.favorite, color: AppColors.error),
                        SizedBox(width: 8),
                        Text('Aturan Kuis'),
                      ],
                    ),
                    content: Text(
                      vm.isPractice
                          ? '• Anda memiliki 3 kesempatan (nyawa).\n'
                              '• Setiap jawaban salah mengurangi 1 kesempatan.\n'
                              '• Kuis latihan: pengulangan hari ini tidak menambah XP.\n'
                              '• Kuis berakhir jika kesempatan habis.'
                          : '• Anda memiliki 3 kesempatan (nyawa).\n'
                              '• Setiap jawaban salah mengurangi 1 kesempatan.\n'
                              '• Setiap jawaban benar memberikan +10 XP.\n'
                              '• Kuis berakhir jika kesempatan habis.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Mengerti'),
                      ),
                    ],
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: List.generate(
                    QuizViewModel.initialLives,
                    (index) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        index < vm.lives
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: AppColors.error,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          // XP Badge — saat latihan, pill menampilkan "Latihan" tanpa
          // akumulasi XP (ronde 10): sebelumnya pill terus menambah
          // +10 XP per jawaban benar sampai +60 XP padahal latihan
          // memberi 0 XP.
          Tooltip(
            message: vm.isPractice
                ? 'Kuis latihan — pengulangan hari ini tidak menambah XP'
                : '+10 XP per jawaban benar',
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    vm.isPractice ? Icons.replay : Icons.bolt,
                    color: AppColors.secondaryDeep,
                    size: 16,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    vm.isPractice ? 'Latihan' : '+${vm.earnedXp} XP',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.secondaryDeep,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress Indicator Tracker
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.margin,
                vertical: AppSpacing.xs,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Pertanyaan ${vm.currentIndex + 1} dari ${vm.questions.length}',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Santai • Tanpa Batas Waktu',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: vm.progressPercentage,
                      backgroundColor: AppColors.surfaceContainer,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                      minHeight: 8,
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable Question & Options
            Expanded(
              child: ScrollConfiguration(
                behavior: const _QuizScrollBehavior(),
                child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.margin,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Question Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.cardPadding),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    q.signCategory ?? 'BISINDO',
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: TextButton.icon(
                                  icon: const Icon(Icons.refresh, size: 16),
                                  label: const Text(
                                    'Ulangi Isyarat',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onPressed: () {},
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(q.prompt, style: AppTypography.headlineMd),
                          const SizedBox(height: AppSpacing.md),

                          // Visual Sign Demonstration Container
                          Container(
                            height: 180,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Stack(
                              children: [
                                if (q.visualAssetUrl != null &&
                                    q.visualAssetUrl!.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    child: Image.network(
                                      q.visualAssetUrl!,
                                      fit: BoxFit.contain,
                                      width: double.infinity,
                                      height: double.infinity,
                                      // Jangan kosongkan gambar saat soal
                                      // berganti: tampilkan gambar soal
                                      // sebelumnya sampai gambar baru siap,
                                      // supaya tidak ada frame kosong dan
                                      // gambar yang selesai dimuat tidak
                                      // memicu pembangunan ulang di tengah
                                      // ketukan (lihat precache di atas).
                                      gaplessPlayback: true,
                                      errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                      ) => _buildSignPlaceholder(q, isAnswerChecked: vm.isAnswerChecked),
                                    ),
                                  )
                                else
                                  _buildSignPlaceholder(q, isAnswerChecked: vm.isAnswerChecked),
                                // Pill arah gerakan hanya tampil kalau
                                // memang ada petunjuk arahnya. Semua soal
                                // dari database punya gestureDirectionHint
                                // null, jadi sebelumnya pill ini selalu
                                // tertulis harfiah 'BISINDO' dan menumpuk
                                // deskripsi soal di bawahnya.
                                if (q.gestureDirectionHint != null &&
                                    q.gestureDirectionHint!.isNotEmpty)
                                  Positioned(
                                    bottom: 12,
                                    left: 12,
                                    right: 12,
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.65,
                                          ),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.arrow_forward,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                q.gestureDirectionHint!,
                                                textAlign: TextAlign.center,
                                                style: AppTypography.bodyMd
                                                    .copyWith(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                softWrap: true,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // 4 Multiple Choice Option Cards
                    ...List.generate(q.options.length, (index) {
                      final option = q.options[index];
                      final optionLetters = ['A', 'B', 'C', 'D'];
                      final isSelected = vm.selectedOptionIndex == index;
                      final isCorrectOption = index == q.correctOptionIndex;

                      Color borderColor = AppColors.outlineVariant;
                      Color bgColor = AppColors.surface;
                      Widget? trailingIcon;

                      if (vm.isAnswerChecked) {
                        if (isCorrectOption) {
                          borderColor = AppColors.successGreen;
                          bgColor = AppColors.primaryContainer;
                          trailingIcon = const Icon(
                            Icons.check_circle,
                            color: AppColors.successGreen,
                          );
                        } else if (isSelected) {
                          borderColor = AppColors.error;
                          bgColor = AppColors.errorContainer;
                          trailingIcon = const Icon(
                            Icons.cancel,
                            color: AppColors.error,
                          );
                        }
                      } else if (isSelected) {
                        borderColor = AppColors.primary;
                        bgColor = AppColors.primaryContainer;
                        trailingIcon = const Icon(
                          Icons.radio_button_checked,
                          color: AppColors.primary,
                        );
                      } else {
                        trailingIcon = const Icon(
                          Icons.radio_button_off,
                          color: AppColors.outline,
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Material(
                          color: bgColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            side: BorderSide(
                              color: borderColor,
                              width:
                                  isSelected ||
                                      (vm.isAnswerChecked && isCorrectOption)
                                  ? 2
                                  : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            onTap: vm.isAnswerChecked
                                ? null
                                : () {
                                    // Petunjuk "Pilih jawaban dulu" hilang
                                    // begitu jawaban dipilih.
                                    if (_showNoAnswerHint) {
                                      setState(
                                        () => _showNoAnswerHint = false,
                                      );
                                    }
                                    vm.selectOption(index);
                                  },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.surfaceContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      optionLetters[index],
                                      style: AppTypography.labelLg.copyWith(
                                        color: isSelected
                                            ? Colors.white
                                            : AppColors.onSurface,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      option.text,
                                      style: AppTypography.bodyLg.copyWith(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  ?trailingIcon,
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    // Jeda 80 px di bawah pilihan dihapus: tombol
                    // "Periksa Jawaban" berada DI LUAR area scroll
                    // (di bawah Expanded), jadi jeda ini hanya membuat
                    // konten lebih tinggi dari viewport dan memaksa
                    // scroll — makin sering scroll, makin sering ketukan
                    // pilihan dianggap geseran dan tidak terpilih.
                  ],
                ),
              ),
              ),
            ),

            // Bottom Feedback Drawer or Check Button
            // AKAR MASALAH TOMBOL (retest ronde 9, 10 Des 2026):
            // "Periksa Jawaban" butuh 2-4 ketukan. Perbaikan ronde 9
            // (tombol selalu aktif + hapus jeda 80 px) hanya menyentuh
            // gejala. Dua akar masalahnya di kode ini:
            //   1. SnackBar "Pilih jawaban dulu yuk!" (perilaku fixed)
            //      menempel di bawah Scaffold dan MENUTUPI tombol
            //      selama 2 detik — tinggal celah ~20 px yang bisa
            //      diklik. Satu ketukan yang gagal memilih jawaban
            //      berubah menjadi zona mati 2 detik di atas tombol.
            //      Perbaikan: petunjuknya sekarang teks inline DI ATAS
            //      tombol (_showNoAnswerHint), tidak pernah menutupi
            //      apa pun dan hilang begitu jawaban dipilih.
            //   2. Tombol "Periksa Jawaban" dan tombol "Lanjut"/"Lihat
            //      Hasil" adalah DUA widget berbeda di dua cabang
            //      if/else — setiap checkAnswer() membongkar tombol
            //      lama dan memasang tombol baru (gesture recognizer
            //      ikut dibuat ulang tepat saat pengguna berinteraksi).
            //      Perbaikan: SATU PrimaryButton dengan key tetap di
            //      slot yang sama; hanya label dan aksinya yang
            //      berganti sesuai keadaan, jadi recognizer-nya tidak
            //      pernah dibongkar saat soal dijawab.
            // Catatan: overlay "Powered by Netlify" dari hosting tetap
            // di luar kode — hilang hanya kalau situs diklaim.
            Container(
              padding: const EdgeInsets.all(AppSpacing.margin),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (vm.isAnswerChecked) ...[
                    // Success or Wrong Banner
                    Row(
                      children: [
                        Icon(
                          vm.isCurrentCorrect
                              ? Icons.check_circle
                              : Icons.cancel,
                          color: vm.isCurrentCorrect
                              ? AppColors.successGreen
                              : AppColors.error,
                          size: 24,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            vm.isCurrentCorrect
                                ? 'Luar Biasa, Jawaban Tepat! 🎉'
                                : 'Kurang Tepat!',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLg.copyWith(
                              color: vm.isCurrentCorrect
                                  ? AppColors.successGreen
                                  : AppColors.error,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      q.explanation,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),

                    // Audio Pronunciation strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              vm.isPlayingAudio
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                              color: AppColors.primary,
                            ),
                            onPressed: vm.playAudio,
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Row(
                              children: List.generate(
                                12,
                                (i) => Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  width: 3,
                                  height: 8 + (i % 4) * 4.0,
                                  decoration: BoxDecoration(
                                    color: vm.isPlayingAudio
                                        ? AppColors.primary
                                        : AppColors.outlineSoft,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Text(
                            q.audioPronunciationDuration ?? '0:02',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                  ],
                  // Petunjuk inline "Pilih jawaban dulu yuk!": tampil
                  // DI ATAS tombol dan tidak pernah menutupi tombol
                  // (akar masalah 1 — lihat komentar di atas Container).
                  if (_showNoAnswerHint && !vm.isAnswerChecked) ...[
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Pilih jawaban dulu yuk!',
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  // Selama hasil disimpan, tombol diganti indikator
                  // loading supaya ketukan pertama langsung terlihat
                  // dan tidak diketuk dua kali.
                  if (_isFinishing)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Menyiapkan hasil...'),
                          ],
                        ),
                      ),
                    )
                  else
                    // SATU tombol aksi dengan key tetap di slot yang
                    // sama, untuk keadaan belum dijawab maupun sudah
                    // dijawab — hanya label dan aksinya yang berganti
                    // (akar masalah 2 — lihat komentar di atas
                    // Container). Tombol tetap SELALU aktif: ketukan
                    // tanpa pilihan menampilkan petunjuk inline di
                    // atas, bukan diam.
                    PrimaryButton(
                      key: const ValueKey('quiz_action_button'),
                      label: !vm.isAnswerChecked
                          ? 'Periksa Jawaban'
                          : (vm.isLastQuestion || vm.isGameOver
                              ? 'Lihat Hasil Kuis'
                              : 'Lanjut Pertanyaan Berikutnya'),
                      icon: vm.isAnswerChecked
                          ? Icons.arrow_forward
                          : Icons.check,
                      onPressed: () {
                        if (!vm.isAnswerChecked) {
                          if (vm.selectedOptionIndex == null) {
                            setState(() => _showNoAnswerHint = true);
                            return;
                          }
                          setState(() => _showNoAnswerHint = false);
                          vm.checkAnswer();
                        } else if (vm.isLastQuestion || vm.isGameOver) {
                          _finishQuiz(context, vm);
                        } else {
                          setState(() => _showNoAnswerHint = false);
                          vm.nextQuestion();
                        }
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignPlaceholder(QuizQuestion q, {bool isAnswerChecked = false}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isAnswerChecked ? Icons.check_circle_outline : Icons.sign_language,
            size: 72,
            color: AppColors.secondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isAnswerChecked ? q.signWord : 'Tebak Isyarat Ini',
            style: AppTypography.labelLg.copyWith(
              color: isAnswerChecked ? Colors.white : Colors.white70,
              letterSpacing: isAnswerChecked ? 2 : 1.2,
              fontWeight: isAnswerChecked ? FontWeight.bold : FontWeight.w600,
            ),
          ),
          // Kalau tidak ada gambar/video, tampilkan deskripsi gerakan
          // dari database supaya soal tetap bisa dijawab — sebelumnya
          // hanya ada ikon tangan dan soal tidak bisa dijawab.
          if (!isAnswerChecked &&
              q.signDescription != null &&
              q.signDescription!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                q.signDescription!,
                style: AppTypography.bodyMd.copyWith(color: Colors.white70),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          if (!isAnswerChecked &&
              (q.signDescription == null || q.signDescription!.isEmpty)) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Gambar & deskripsi belum tersedia',
              style: AppTypography.labelMd.copyWith(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
