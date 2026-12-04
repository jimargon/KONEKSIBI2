import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/models/quiz_result_dto.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/profile_sync.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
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
    );
    if (mounted) {
      setState(() => _vm = vm);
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
  Future<void> _finishQuiz(BuildContext context, QuizViewModel vm) async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);

    SupabaseService? supabase;
    try {
      supabase = context.read<SupabaseService>();
    } catch (_) {}

    int xpBefore = 0;
    int verifiedXp = 0;
    int verifiedLevel = 1;
    int verifiedStreak = 0;
    bool xpSaved = true;
    final newBadges = <String>[];

    if (supabase != null) {
      try {
        final before = await supabase.getProfile();
        xpBefore = int.tryParse(before?['xp']?.toString() ?? '0') ?? 0;
      } catch (_) {}

      // 1. XP + streak (diverifikasi dengan baca ulang di dalam
      //    recordStudyDay; kalau belum naik, dicoba sekali lagi).
      try {
        final saved = await supabase.recordStudyDay(xpToAdd: vm.earnedXp);
        verifiedXp = saved['xp'] ?? xpBefore;
        verifiedLevel = saved['level'] ?? 1;
        verifiedStreak = saved['streak'] ?? 0;
        xpSaved = (saved['saved'] ?? 1) == 1;
      } catch (_) {
        xpSaved = false;
      }

      // 2. Hasil kuis + lencana kuis, paralel (tidak saling tergantung).
      await Future.wait([
        () async {
          try {
            await supabase!.saveQuizResult(
              QuizResultDto(
                id: '',
                lessonId: widget.lessonId,
                skor: vm.correctCount,
                totalSoal: vm.questions.length,
                waktu: DateTime.now().toIso8601String(),
                jawabanBenar: vm.correctCount,
                jawabanSalah: vm.wrongCount,
                quizId: widget.lessonId.isEmpty ? null : widget.lessonId,
              ),
            );
          } catch (_) {}
        }(),
        () async {
          try {
            if (await supabase!.awardBadge('Kuis Pertama')) {
              newBadges.add('Kuis Pertama');
            }
          } catch (_) {}
        }(),
        () async {
          try {
            if (vm.questions.isNotEmpty &&
                vm.correctCount == vm.questions.length) {
              if (await supabase!.awardBadge('Kuis Sempurna')) {
                newBadges.add('Kuis Sempurna');
              }
            }
          } catch (_) {}
        }(),
      ]);

      // 3. Progres modul: nilai kuis ini jadi persen modulnya
      // (jawaban benar / total soal). Hanya untuk kuis modul
      // (lessonId berupa UUID); kuis harian tidak punya modul.
      // Nilai lama yang lebih tinggi tidak diturunkan.
      if (widget.lessonId.contains('-') && vm.questions.isNotEmpty) {
        try {
          final scorePercent =
              ((vm.correctCount / vm.questions.length) * 100).round();
          final existing = await supabase.getUserProgress();
          final oldRow = existing[widget.lessonId];
          final oldPercent = (oldRow?['persen'] as num?)?.toInt() ?? 0;
          final alreadyDone = oldRow?['selesai'] == true;
          final newPercent =
              scorePercent > oldPercent ? scorePercent : oldPercent;
          await supabase.saveUserProgress(
            lessonId: widget.lessonId,
            persen: newPercent,
            selesai: alreadyDone || newPercent >= 100,
          );
          if (newPercent >= 100) {
            try {
              final storage = context.read<LocalStorageService>();
              await storage.markLessonCompleted(widget.lessonId);
            } catch (_) {}
          }
        } catch (_) {}
      }

      // 4. Lencana yang syaratnya sudah terpenuhi tapi belum tercatat
      //    (misalnya modul sudah 100% dari sebelum perbaikan ini).
      try {
        final synced = await supabase.syncEarnedBadges();
        for (final b in synced) {
          if (!newBadges.contains(b)) newBadges.add(b);
        }
      } catch (_) {}

      // 5. Baca ulang profil: angka di layar hasil adalah angka yang
      //    benar-benar tersimpan di database, bukan perkiraan lokal.
      try {
        final fresh = await supabase.getProfile();
        if (fresh != null) {
          verifiedXp =
              int.tryParse(fresh['xp']?.toString() ?? '') ?? verifiedXp;
          verifiedLevel =
              int.tryParse(fresh['level']?.toString() ?? '') ?? verifiedLevel;
          verifiedStreak =
              int.tryParse(fresh['streak']?.toString() ?? '') ?? verifiedStreak;
        }
      } catch (_) {}
      if (vm.earnedXp > 0) {
        xpSaved = verifiedXp >= xpBefore + vm.earnedXp;
      }

      // 6. Beri tahu semua layar: Profil, Belajar, dan Beranda
      //    memuat ulang dari Supabase sekarang juga.
      try {
        context.read<LessonRepository>().invalidateProgress(widget.lessonId);
      } catch (_) {}
      ProfileSync.notifyChanged();
    }

    try {
      final userRepo = context.read<UserRepository>();
      final storage = context.read<LocalStorageService>();
      final user = storage.getUser();
      if (user != null) {
        userRepo.recordStudyTime(
          userId: user.id,
          durationSeconds: vm.elapsedSeconds,
          xpEarned: vm.earnedXp,
        );
      }
    } catch (_) {}

    if (!mounted) return;

    final scorePercentage = vm.questions.isEmpty
        ? 0
        : ((vm.correctCount / vm.questions.length) * 100).round();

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
      score: vm.correctCount,
      totalQuestions: vm.questions.length,
      xpGained: vm.earnedXp,
      streakDays: verifiedStreak,
      durationSeconds: vm.elapsedSeconds,
      correctCount: vm.correctCount,
      needsImprovementCount: vm.wrongCount,
      aiPrecision: scorePercentage,
      aiRecommendation: scorePercentage >= 70
          ? 'Pemahaman kosakata BISINDO Anda sangat solid! Anda siap lanjut ke materi tingkat berikutnya.'
          : 'Perbanyak latihan bentuk tangan dan ritme gerakan untuk memperkuat akurasi pengenalan.',
      recommendationSign: recommendationSign,
      newBadges: newBadges,
      xpSaved: xpSaved,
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

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PracticeResultView(evaluation: evaluation),
      ),
    );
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
                    content: const Text(
                      '• Anda memiliki 3 kesempatan (nyawa).\n'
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
          // XP Badge
          Tooltip(
            message: '+10 XP per jawaban benar',
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.bolt,
                    color: AppColors.secondaryDeep,
                    size: 16,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '+${vm.earnedXp} XP',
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
                                      errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                      ) => _buildSignPlaceholder(q, isAnswerChecked: vm.isAnswerChecked),
                                    ),
                                  )
                                else
                                  _buildSignPlaceholder(q, isAnswerChecked: vm.isAnswerChecked),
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
                                              q.gestureDirectionHint ??
                                                  'BISINDO',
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
                                : () => vm.selectOption(index),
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
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ),

            // Bottom Feedback Drawer or Check Button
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
                              Text('Menyimpan hasil...'),
                            ],
                          ),
                        ),
                      )
                    else
                      PrimaryButton(
                        label: vm.isLastQuestion || vm.isGameOver
                            ? 'Lihat Hasil Kuis'
                            : 'Lanjut Pertanyaan Berikutnya',
                        icon: Icons.arrow_forward,
                        onPressed: () {
                          if (vm.isLastQuestion || vm.isGameOver) {
                            _finishQuiz(context, vm);
                          } else {
                            vm.nextQuestion();
                          }
                        },
                      ),
                  ] else ...[
                    PrimaryButton(
                      label: 'Periksa Jawaban',
                      icon: Icons.check,
                      onPressed: vm.selectedOptionIndex == null
                          ? null
                          : vm.checkAnswer,
                    ),
                  ],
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
                maxLines: 2,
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
