import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/features/practice/view_models/practice_result_view_model.dart';
import 'package:provider/provider.dart';

/// Layar 8: Hasil Evaluasi Praktik & Ringkasan Skor (Stitch Screen 823119afb99f4252ad5acaef3c26384c).
/// Menampilkan grafik donut akurasi pengenalan gestur, reward XP/streak, metrik trio,
/// rekomendasi AI guru, dan rincian evaluasi per kosakata BISINDO.
class PracticeResultView extends StatelessWidget {
  final PracticeEvaluation evaluation;

  const PracticeResultView({
    super.key,
    required this.evaluation,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PracticeResultViewModel>(
      create: (ctx) => PracticeResultViewModel(
        evaluation: evaluation,
        lessonRepository: ctx.read<LessonRepository>(),
        localStorageService: ctx.read<LocalStorageService>(),
      ),
      child: const _PracticeResultContent(),
    );
  }
}

class _PracticeResultContent extends StatelessWidget {
  const _PracticeResultContent();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PracticeResultViewModel>();
    final eval = viewModel.evaluation;
    final authRepo = context.read<AuthRepository>();
    final userName = authRepo.currentUser?.nama.isNotEmpty == true
        ? authRepo.currentUser!.nama
        : 'Teman Belajar';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MODUL BELAJAR',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
            Text(
              'Hasil Evaluasi Praktik',
              style: AppTypography.titleLg.copyWith(
                color: AppColors.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.volume_up, color: AppColors.onSurfaceVariant),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_border, color: AppColors.onSurfaceVariant),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Lencana baru yang terbuka di kuis ini: langsung
                    // diberitahukan di sini (bukan hanya di daftar
                    // notifikasi), dan hanya untuk lencana BARU.
                    if (eval.newBadges.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.emoji_events,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Lencana Terbuka!',
                                    style: AppTypography.titleMd.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ...eval.newBadges.map(
                              (b) => Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        b,
                                        style: AppTypography.bodyMd.copyWith(
                                          color: AppColors.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    // Kalau XP gagal tersimpan (misalnya jaringan putus
                    // atau aturan database menolak), katakan jujur —
                    // jangan tampilkan "+50 XP" seolah sudah tersimpan.
                    if (!eval.xpSaved) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'XP belum tersimpan. Periksa koneksi lalu ulangi kuis.',
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    // Pengulangan kuis harian di hari yang sama adalah
                    // latihan (ronde 8): skor tetap tersimpan, tapi XP 0.
                    // Tulis jujur di layar hasil — jangan tampilkan
                    // "+60 XP" seolah itu pengerjaan pertama hari ini.
                    if (eval.isPracticeRepeat) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Latihan: kuis harian hari ini sudah kamu selesaikan sebelumnya, jadi pengulangan ini tidak menambah XP. Skor tetap tersimpan.',
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    // 1. Celebration Hero Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Motivation Ribbon
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.workspace_premium, size: 16, color: AppColors.primary),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Pencapaian Luar Biasa!',
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelMd.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          Text(
                            'Hebat Sekali, $userName! 🎉',
                            textAlign: TextAlign.center,
                            style: AppTypography.headlineLg.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Kamu berhasil menyelesaikan Latihan Gestur ${eval.lessonTitle} dengan predikat Lulus.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          // Donut Score Visualization
                          SizedBox(
                            width: 140,
                            height: 140,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 130,
                                  height: 130,
                                  child: CircularProgressIndicator(
                                    value: eval.totalQuestions > 0
                                        ? (eval.accuracyPercentage / 100.0).clamp(0.0, 1.0)
                                        : 0.0,
                                    strokeWidth: 12,
                                    backgroundColor: AppColors.surfaceContainer,
                                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                                    strokeCap: StrokeCap.round,
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${(eval.correctCount > 0 || eval.score > eval.totalQuestions) ? eval.correctCount : eval.score}',
                                          style: AppTypography.displayLg.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '/${eval.totalQuestions}',
                                          style: AppTypography.titleLg.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '${eval.accuracyPercentage.round()}% Akurasi',
                                      style: AppTypography.labelSm.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          // Quick Reward Pills Trio
                          Row(
                            children: [
                              Expanded(
                                child: _buildRewardPill(
                                  icon: Icons.bolt,
                                  iconColor: AppColors.primary,
                                  iconBg: AppColors.primary.withValues(alpha: 0.12),
                                  value: '+${eval.xpGained} XP',
                                  label: 'Poin Belajar',
                                  valueColor: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildRewardPill(
                                  icon: Icons.local_fire_department,
                                  iconColor: AppColors.secondary,
                                  iconBg: AppColors.secondaryContainer.withValues(alpha: 0.2),
                                  value: '${eval.streakDays} Hari',
                                  label: 'Streak',
                                  valueColor: AppColors.secondary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildRewardPill(
                                  icon: Icons.timer,
                                  iconColor: AppColors.onSurfaceVariant,
                                  iconBg: AppColors.surfaceContainerHighest,
                                  value: eval.durationString,
                                  label: 'Waktu',
                                  valueColor: AppColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 2. Summary Metric Trio
                    Row(
                      children: [
                        Expanded(
                          child: _buildMetricTile(
                            icon: Icons.check_circle,
                            iconColor: AppColors.primary,
                            category: 'BENAR',
                            value: '${eval.correctCount} Soal',
                            caption: 'Sudah mantap',
                            valueColor: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMetricTile(
                            icon: Icons.sync_problem,
                            iconColor: AppColors.secondary,
                            category: 'LATIHAN',
                            value: '${eval.needsImprovementCount} Soal',
                            caption: 'Perlu ulangan',
                            valueColor: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildMetricTile(
                            icon: Icons.front_hand,
                            iconColor: AppColors.tertiary,
                            category: 'GESTUR',
                            value: '${eval.aiPrecision}%',
                            caption: 'Presisi AI',
                            valueColor: AppColors.tertiary,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 3. AI Recommendation Banner
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.tertiaryContainer, AppColors.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.tertiary.withValues(alpha: 0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Icon(Icons.smart_toy, color: AppColors.tertiaryFixed, size: 22),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'REKOMENDASI AI GURU',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.tertiaryFixed,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  eval.aiRecommendation,
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.onTertiaryContainer,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    backgroundColor: AppColors.surfaceContainerLowest,
                                    foregroundColor: AppColors.primary,
                                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  ),
                                  icon: const Icon(Icons.videocam, size: 16),
                                  label: Text(
                                    'Buka Latihan Kamera AI',
                                    style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 4. Breakdown Section Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.fact_check, size: 20, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Evaluasi Jawaban Isyarat',
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            '${eval.items.length} Pertanyaan',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.sm),

                    // 5. Question Breakdown List
                    ...eval.items.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final item = entry.value;
                      return _buildEvaluationItemCard(context, idx, item);
                    }),

                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),

            // 6. Bottom Sticky Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.outlineVariant),
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.replay, size: 18),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Ulangi Kuis',
                            maxLines: 1,
                            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                          elevation: 2,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Lanjut Materi Baru',
                            maxLines: 1,
                            style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardPill({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.labelMd.copyWith(
              color: valueColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required Color iconColor,
    required String category,
    required String value,
    required String caption,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  category,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.titleLg.copyWith(
              color: valueColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            caption,
            style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildEvaluationItemCard(BuildContext context, int index, SignEvaluationItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: item.isCorrect
                        ? AppColors.primaryFixed.withValues(alpha: 0.3)
                        : AppColors.secondaryFixed.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      item.isCorrect ? Icons.front_hand : Icons.waving_hand,
                      color: item.isCorrect ? AppColors.primary : AppColors.secondary,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Soal $index · ${item.category}',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: item.isCorrect
                                  ? AppColors.primaryFixed.withValues(alpha: 0.4)
                                  : AppColors.secondaryFixed.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.isCorrect ? Icons.check : Icons.close,
                                  size: 12,
                                  color: item.isCorrect ? AppColors.primaryDark : AppColors.secondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.isCorrect ? 'Benar' : 'Perlu Diperbaiki',
                                  style: AppTypography.labelSm.copyWith(
                                    color: item.isCorrect ? AppColors.primaryDark : AppColors.secondary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '"${item.signLabel}"',
                        style: AppTypography.titleMd.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (item.isCorrect)
                        Text(
                          'Pilihan Anda: ${item.userAnswer}',
                          style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                        )
                      else ...[
                        Text(
                          'Jawaban Anda: ${item.userAnswer}',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.secondary,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        Text(
                          'Kunci Benar: ${item.correctAnswer}',
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 14, color: AppColors.secondary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          item.feedback,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: const Size(0, 28),
                  ),
                  icon: const Icon(Icons.play_circle_outline, size: 16, color: AppColors.primary),
                  label: Text(
                    'Tinjau Gerakan',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Menampilkan animasi peninjauan gestur "${item.signLabel}".'),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
