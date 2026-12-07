import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../data/repositories/dictionary_repository.dart';
import '../../../../data/services/tts_service.dart';
import '../../../../domain/models/lesson.dart';
import '../../../../domain/models/sign.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../dictionary/view_models/dictionary_view_model.dart';
import '../../dictionary/views/sign_detail_view.dart';
import '../../quiz/views/quiz_view.dart';
import '../view_models/lesson_detail_view_model.dart';

/// Layar Detail Pelajaran Isyarat (Stitch Screen ID: 88488e9cff3447bbbbecd9cc92f8dcb2)
class LessonDetailView extends StatefulWidget {
  final Lesson lesson;

  const LessonDetailView({
    super.key,
    required this.lesson,
  });

  @override
  State<LessonDetailView> createState() => _LessonDetailViewState();
}

class _LessonDetailViewState extends State<LessonDetailView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LessonDetailViewModel>().init(widget.lesson);
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LessonDetailViewModel>();
    final currentSign = viewModel.currentSign;
    final langkahPanduan = currentSign?.langkahPanduan;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MODUL BELAJAR',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            Text(
              widget.lesson.judul,
              style: AppTypography.titleMd.copyWith(
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.quiz_outlined),
            tooltip: 'Kuis Pemahaman',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuizView(
                    chapterTitle: widget.lesson.judul,
                    lessonId: widget.lesson.id,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.volume_up_outlined),
            tooltip: 'Putar Suara Kata',
            onPressed: () async {
              final ok = await context
                  .read<TtsService>()
                  .speak(currentSign?.label ?? '');
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Suara belum tersedia di perangkat ini.'),
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: Icon(
              currentSign != null &&
                      context
                          .read<DictionaryRepository>()
                          .isBookmarked(currentSign.id)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
            ),
            tooltip: 'Simpan Bookmark',
            onPressed: () async {
              final sign = currentSign;
              if (sign == null) return;
              final repo = context.read<DictionaryRepository>();
              await repo.toggleBookmark(sign.id);
              // Kamus membaca jumlah tersimpan dari store yang sama —
              // beri tahu tampilannya supaya hitungannya ikut berubah.
              try {
                context.read<DictionaryViewModel>().refreshBookmarkState();
              } catch (_) {}
              if (!context.mounted) return;
              final saved = repo.isBookmarked(sign.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    saved
                        ? 'Isyarat tersimpan ke bookmark.'
                        : 'Isyarat dihapus dari bookmark.',
                  ),
                  duration: const Duration(seconds: 1),
                ),
              );
              setState(() {});
            },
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
                    // 1. Status & Progress Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.school, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${widget.lesson.kategori} BISINDO',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${viewModel.currentSignIndex + 1} / ${viewModel.totalSigns} Isyarat',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: LinearProgressIndicator(
                              value: viewModel.totalSigns == 0
                                  ? 0
                                  : (viewModel.currentSignIndex + 1) / viewModel.totalSigns,
                              minHeight: 6,
                              backgroundColor: AppColors.surfaceContainer,
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Pilihan Tampilan:',
                                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainer,
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        if (viewModel.isMirrorMode) viewModel.toggleMirrorMode();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: !viewModel.isMirrorMode ? AppColors.surface : Colors.transparent,
                                          borderRadius: BorderRadius.circular(AppRadius.pill),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.draw_outlined, size: 14, color: AppColors.primary),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Ilustrasi',
                                              style: AppTypography.labelSm.copyWith(
                                                color: !viewModel.isMirrorMode ? AppColors.primary : AppColors.onSurfaceVariant,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () {
                                        if (!viewModel.isMirrorMode) viewModel.toggleMirrorMode();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: viewModel.isMirrorMode ? AppColors.surface : Colors.transparent,
                                          borderRadius: BorderRadius.circular(AppRadius.pill),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.videocam_outlined, size: 14, color: AppColors.primary),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Cermin Video',
                                              style: AppTypography.labelSm.copyWith(
                                                color: viewModel.isMirrorMode ? AppColors.primary : AppColors.onSurfaceVariant,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 2. Hero Visualization Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryFixed,
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  'BISINDO BAKU',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: () => viewModel.toggleSpeed(),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceContainer,
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.speed, size: 14, color: AppColors.primary),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${viewModel.playbackSpeed}x',
                                            style: AppTypography.labelSm.copyWith(
                                              color: AppColors.onSurfaceVariant,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    icon: const Icon(Icons.replay, size: 20, color: AppColors.primary),
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Memutar ulang gerakan...'),
                                          duration: Duration(milliseconds: 700),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),

                          // Tombol kuis di atas gambar, supaya langsung
                          // terlihat tanpa harus gulir sampai bawah
                          // (tombol yang sama juga ada di bawah).
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.play_circle_outline, size: 18),
                              label: const Text('Mulai Kuis Bab Ini'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.secondary,
                                side: const BorderSide(color: AppColors.secondary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => QuizView(
                                      chapterTitle: widget.lesson.judul,
                                      lessonId: widget.lesson.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          // Gesture Image Canvas (Menggunakan AspectRatio untuk visualisasi video/cermin)
                          AspectRatio(
                            aspectRatio: 4 / 3,
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (currentSign != null)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: Transform(
                                        alignment: Alignment.center,
                                        transform: Matrix4.diagonal3Values(
                                          viewModel.isMirrorMode ? -1.0 : 1.0,
                                          1.0,
                                          1.0,
                                        ),
                                        child: _buildSignImage(currentSign),
                                      ),
                                    ),
                                  Positioned(
                                    bottom: 10,
                                    left: 12,
                                    right: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.05),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: AppColors.secondary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Arah: ${currentSign?.arahGerak ?? "Belum ada info arah"}',
                                              style: AppTypography.labelSm.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.onSurface,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(Icons.navigation_outlined, size: 16, color: AppColors.secondary),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: AppSpacing.sm),
                          // Status video: jujur kalau videonya belum ada
                          // di database (misalnya HALO), jangan biarkan
                          // pengguna mengira ada video yang bisa diputar.
                          Row(
                            children: [
                              Icon(
                                (currentSign?.videoUrl ?? '').isNotEmpty
                                    ? Icons.videocam_outlined
                                    : Icons.videocam_off_outlined,
                                size: 16,
                                color: AppColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  (currentSign?.videoUrl ?? '').isNotEmpty
                                      ? 'Video isyarat tersedia'
                                      : 'Video belum tersedia',
                                  style: AppTypography.labelMd.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: ValueListenableBuilder<bool>(
                                  // Status bicara dari TtsService: selama suara
                                  // sedang dibacakan, tombol menampilkan
                                  // "Membacakan..." dan nonaktif — sebelumnya
                                  // tidak ada tanda apa pun saat berbicara,
                                  // jadi gagal diam-diam tidak terlihat.
                                  valueListenable:
                                      context.read<TtsService>().speaking,
                                  builder: (context, isSpeaking, _) {
                                    return TextButton.icon(
                                      icon: const Icon(Icons.volume_up,
                                          size: 18,
                                          color: AppColors.primary),
                                      label: Text(
                                        isSpeaking
                                            ? 'Membacakan...'
                                            : 'Dengarkan Kata',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onPressed: isSpeaking
                                          ? null
                                          : () async {
                                              final ok = await context
                                                  .read<TtsService>()
                                                  .speak(
                                                      currentSign?.label ?? '');
                                              if (!ok && context.mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Suara belum tersedia di perangkat ini.',
                                                    ),
                                                  ),
                                                );
                                              }
                                            },
                                    );
                                  },
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  currentSign != null &&
                                          context
                                              .read<DictionaryRepository>()
                                              .isBookmarked(currentSign.id)
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: AppColors.primary,
                                ),
                                tooltip: 'Simpan ke Kamus',
                                onPressed: () async {
                                  final sign = currentSign;
                                  if (sign == null) return;
                                  final repo =
                                      context.read<DictionaryRepository>();
                                  await repo.toggleBookmark(sign.id);
                                  // Kamus membaca jumlah tersimpan dari store
                                  // yang sama — beri tahu tampilannya supaya
                                  // hitungannya ikut berubah.
                                  try {
                                    context
                                        .read<DictionaryViewModel>()
                                        .refreshBookmarkState();
                                  } catch (_) {}
                                  if (context.mounted) setState(() {});
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 3. Sign Name & Meta Details
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  currentSign?.label ?? 'Isyarat',
                                  style: AppTypography.headlineLg.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Tingkat: ${currentSign?.levelKesulitan ?? "Dasar"}',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.outline,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (currentSign?.deskripsiGerakan ?? '').isNotEmpty
                                ? currentSign!.deskripsiGerakan
                                : 'Deskripsi gerakan belum tersedia.',
                            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              _buildPillTag(currentSign?.tipeTangan ?? 'Tangan Dominan', Icons.pan_tool_outlined, AppColors.tertiary),
                              _buildPillTag(currentSign?.tipeGerakan ?? 'Gerakan Satu Arah', Icons.trending_flat, AppColors.secondary),
                              _buildPillTag('Level: ${currentSign?.levelKesulitan ?? "Pemula"}', Icons.verified_outlined, AppColors.primary),
                            ],
                          ),
                          // Contoh kalimat dari database (per isyarat, bukan template).
                          if ((currentSign?.contohKalimat ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Contoh Kalimat',
                                    style: AppTypography.labelMd.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    currentSign!.contohKalimat!,
                                    style: AppTypography.bodyMd.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          // Video isyarat (kalau ada di database) — dibuka
                          // di halaman detail Kamus yang memutar video.
                          if ((currentSign?.videoUrl ?? '').isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.play_circle_outline, size: 18),
                                label: const Text('Lihat Video Isyarat'),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => SignDetailView(
                                        sign: currentSign!,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 4. Step-by-Step Gesture Execution Guide
                    Text(
                      'Panduan Gerak Langkah demi Langkah',
                      style: AppTypography.titleMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (langkahPanduan != null && langkahPanduan.isNotEmpty)
                      ...langkahPanduan.map(
                        (step) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _buildStepCard(
                            stepNumber: step.stepNumber,
                            title: step.title,
                            icon: _getStepIcon(step.stepNumber),
                            desc: step.description,
                          ),
                        ),
                      )
                    else if ((currentSign?.deskripsiGerakan ?? '').isNotEmpty)
                      _buildStepCard(
                        stepNumber: 1,
                        title: 'Gerakan',
                        icon: Icons.front_hand,
                        desc: currentSign!.deskripsiGerakan,
                      )
                    else
                      _buildStepCard(
                        stepNumber: 1,
                        title: 'Panduan belum tersedia',
                        icon: Icons.front_hand,
                        desc:
                            'Panduan langkah untuk isyarat ini belum tersedia. Isi dulu deskripsi dan langkah gerakannya dari sumber yang sudah dicek guru Tuli.',
                      ),

                    const SizedBox(height: AppSpacing.md),

                    // 5. Special Cultural / BISINDO Tip Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.secondaryFixed,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.lightbulb_outline, size: 20, color: AppColors.secondaryDeep),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Perhatian Khusus',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  currentSign?.perhatianKhusus ??
                                      'Belum ada catatan khusus untuk isyarat ini.',
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 6. Prominent Quiz Banner
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.secondary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.quiz_outlined, color: AppColors.secondary, size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Kuis Pemahaman Modul',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.secondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  '+10 XP / jawaban benar',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.onSecondary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sudah menguasai gerakan isyarat "${currentSign?.label ?? 'materi ini'}"? Uji ingatan dan kemampuan visualmu sekarang!',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.play_circle_outline, size: 18),
                              label: const Text('Mulai Kuis Bab Ini'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.secondary,
                                side: const BorderSide(color: AppColors.secondary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => QuizView(
                                      chapterTitle: widget.lesson.judul,
                                      lessonId: widget.lesson.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tombol "Tandai Selesai" SELALU terlihat — sebelumnya
                    // tombol ini disembunyikan kalau modul sudah selesai
                    // (if (!isCompleted)), jadi akun yang sudah 100% di
                    // semua modul tidak pernah melihatnya di pelajaran
                    // mana pun. Kalau modul sudah selesai, tombolnya
                    // tampil nonaktif sebagai penanda ("Modul sudah
                    // selesai ✓"). Setelah ditekan, halaman TIDAK langsung
                    // ditutup — sebelumnya Navigator.pop() langsung jalan
                    // sehingga SnackBar hampir tidak sempat terlihat.
                    // Sekarang tombolnya berubah jadi keadaan selesai di
                    // halaman ini juga (isCompleted jadi true).
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          icon: Icon(
                            viewModel.isCompleted
                                ? Icons.check_circle
                                : Icons.check_circle_outline,
                            size: 18,
                          ),
                          label: Text(
                            viewModel.isCompleted
                                ? 'Modul sudah selesai ✓'
                                : 'Tandai Selesai',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: viewModel.isCompleted
                              ? null
                              : () async {
                                  await viewModel.markCompleted();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Selamat! Modul ini telah selesai dipelajari 🎉'),
                                        backgroundColor: AppColors.primary,
                                      ),
                                    );
                                  }
                                },
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Sebelumnya',
                        icon: Icons.arrow_back,
                        onPressed: viewModel.hasPrevious ? () => viewModel.previousSign() : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: PrimaryButton(
                        label: viewModel.hasNext
                            ? 'Lanjut Isyarat'
                            : (viewModel.isCompleted
                                ? 'Modul Selesai ✓'
                                : 'Tandai Selesai ✓'),
                        icon: viewModel.hasNext ? Icons.arrow_forward : Icons.check_circle_outline,
                        // Isyarat terakhir + modul sudah selesai: tombol
                        // nonaktif (bukan hilang). Isyarat terakhir + modul
                        // belum selesai: tandai selesai tanpa menutup
                        // halaman, supaya SnackBar sempat terlihat.
                        onPressed: viewModel.hasNext
                            ? () => viewModel.nextSign()
                            : (viewModel.isCompleted
                                ? null
                                : () async {
                                    await viewModel.markCompleted();
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Selamat! Modul ini telah selesai dipelajari 🎉'),
                                          backgroundColor: AppColors.primary,
                                        ),
                                      );
                                    }
                                  }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillTag(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getStepIcon(int stepNumber) {
    switch (stepNumber) {
      case 1:
        return Icons.front_hand;
      case 2:
        return Icons.air;
      case 3:
        return Icons.sentiment_satisfied;
      default:
        return Icons.check_circle_outline;
    }
  }

  /// Foto isyarat: 'assets/...' dari seed Supabase dibuka sebagai aset
  /// lokal, URL http(s) dibuka dari jaringan. Kalau belum ada foto, tampil
  /// ikon netral — bukan foto isyarat lain.
  /// Placeholder kalau gambar belum tersedia di database (misalnya
  /// Angka 0-9 dan 8 sapaan): mengisi penuh area hero dengan teks yang
  /// jelas ("Gambar belum tersedia" + status video), bukan kotak biru
  /// kosong berisi ikon kecil tanpa teks.
  Widget _buildNoImagePlaceholder(Sign sign) {
    final hasVideo = (sign.videoUrl ?? '').isNotEmpty;
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: AppColors.surfaceContainerLow,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.front_hand,
            size: 56,
            color: AppColors.primary,
          ),
          const SizedBox(height: 8),
          Text(
            'Gambar belum tersedia',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurface,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            sign.label,
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            hasVideo
                ? 'Video tersedia — ketuk "Lihat Video Isyarat" di bawah'
                : 'Video belum tersedia',
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSignImage(Sign sign) {
    if (sign.gambarUrl.isEmpty) {
      return _buildNoImagePlaceholder(sign);
    }
    if (sign.gambarUrl.startsWith('assets/')) {
      return Image.asset(
        sign.gambarUrl,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            _buildNoImagePlaceholder(sign),
      );
    }
    return Image.network(
      sign.gambarUrl,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          _buildNoImagePlaceholder(sign),
    );
  }


  Widget _buildStepCard({
    required int stepNumber,
    required String title,
    required IconData icon,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primaryContainer,
            child: Text(
              '$stepNumber',
              style: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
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
                        title,
                        style: AppTypography.titleMd.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(icon, size: 18, color: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
