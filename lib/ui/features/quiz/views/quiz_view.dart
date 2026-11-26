import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/domain/models/quiz_question.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/primary_button.dart';
import 'package:isyarat/ui/features/practice/views/practice_result_view.dart';
import 'package:isyarat/ui/features/quiz/view_models/quiz_view_model.dart';

class QuizView extends StatelessWidget {
  final String chapterTitle;
  final String lessonId;
  final QuizViewModel? viewModel;

  const QuizView({
    super.key,
    this.chapterTitle = 'Bab 4: Sehari-hari',
    this.lessonId = 'lesson_4',
    this.viewModel,
  });

  @override
  Widget build(BuildContext context) {
    if (viewModel != null) {
      return ChangeNotifierProvider<QuizViewModel>.value(
        value: viewModel!,
        child: _QuizContent(chapterTitle: chapterTitle, lessonId: lessonId),
      );
    }
    return ChangeNotifierProvider<QuizViewModel>(
      create: (_) => QuizViewModel(),
      child: _QuizContent(chapterTitle: chapterTitle, lessonId: lessonId),
    );
  }
}

class _QuizContent extends StatelessWidget {
  final String chapterTitle;
  final String lessonId;

  const _QuizContent({required this.chapterTitle, required this.lessonId});

  void _finishQuiz(BuildContext context, QuizViewModel vm) {
    try {
      final userRepo = context.read<UserRepository>();
      final storage = context.read<LocalStorageService>();
      final user = storage.getUser();
      if (user != null) {
        userRepo.recordStudyTime(
          userId: user.id,
          durationSeconds: 135,
          xpEarned: vm.earnedXp,
        );
      }
    } catch (_) {}

    final scorePercentage = vm.questions.isEmpty
        ? 0
        : ((vm.correctCount / vm.questions.length) * 100).round();

    final evaluation = PracticeEvaluation(
      id: 'eval_quiz_${DateTime.now().millisecondsSinceEpoch}',
      lessonId: lessonId,
      lessonTitle: 'Kuis $chapterTitle',
      score: vm.correctCount,
      totalQuestions: vm.questions.length,
      xpGained: vm.earnedXp,
      streakDays: 5,
      durationSeconds: 135,
      correctCount: vm.correctCount,
      needsImprovementCount: vm.wrongCount,
      aiPrecision: scorePercentage,
      aiRecommendation: scorePercentage >= 70
          ? 'Pemahaman kosakata BISINDO Anda sangat solid! Anda siap lanjut ke materi tingkat berikutnya.'
          : 'Perbanyak latihan bentuk tangan dan ritme gerakan untuk memperkuat akurasi pengenalan.',
      recommendationSign: 'TERIMA KASIH',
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
          accuracy: isCorrect ? 0.95 : 0.35,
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
              chapterTitle,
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
                      '• Setiap jawaban benar memberikan +20 XP.\n'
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
            message: '+20 XP per jawaban benar',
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
        ],
      ),
    );
  }
}
