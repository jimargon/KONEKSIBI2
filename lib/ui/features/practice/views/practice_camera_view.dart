import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/lesson.dart';
import 'package:isyarat/domain/models/sign.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/camera_feed/camera_feed_view.dart';
import 'package:isyarat/ui/features/practice/view_models/practice_camera_view_model.dart';
import 'package:isyarat/ui/features/practice/views/practice_result_view.dart';
import 'package:isyarat/ui/features/practice/widgets/camera_permission_dialog.dart';
import 'package:isyarat/ui/features/practice/widgets/hand_skeleton_painter.dart';
import 'package:provider/provider.dart';

/// Layar 7: Latihan Kamera Interaktif (Stitch Screen 3adb6d54ad674addb3ccf1aa4d0b0adb).
/// Menampilkan umpan kamera AI offline, overlay kerangka 21 landmark sendi tangan,
/// HUD akurasi waktu-nyata, kartu target gestur, dan evaluasi pengenalan instan.
class PracticeCameraView extends StatelessWidget {
  final Lesson lesson;
  final Sign? targetSign;

  const PracticeCameraView({
    super.key,
    required this.lesson,
    this.targetSign,
  });

  @override
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PracticeCameraViewModel>(
      create: (ctx) {
        final initialIndex = targetSign != null
            ? lesson.signs.indexWhere((s) => s.id == targetSign!.id)
            : 0;
        UserRepository? userRepo;
        try {
          userRepo = ctx.read<UserRepository>();
        } catch (_) {}
        final vm = PracticeCameraViewModel(
          gestureDetectionService: ctx.read<GestureDetectionService>(),
          lessonRepository: ctx.read<LessonRepository>(),
          localStorageService: ctx.read<LocalStorageService>(),
          lesson: lesson,
          initialSignIndex: initialIndex < 0 ? 0 : initialIndex,
          userRepository: userRepo,
        );
        return vm;
      },
      child: const _PracticeCameraContent(),
    );
  }
}

class _PracticeCameraContent extends StatefulWidget {
  const _PracticeCameraContent();

  @override
  State<_PracticeCameraContent> createState() => _PracticeCameraContentState();
}

class _PracticeCameraContentState extends State<_PracticeCameraContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PracticeCameraViewModel>().startSession();
      }
    });
  }
  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PracticeCameraViewModel>();
    final detState = viewModel.detectionState;
    final currentSign = viewModel.currentSign;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.9),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () {
            viewModel.stopSession();
            Navigator.of(context).pop();
          },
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
              viewModel.lesson.judul.isNotEmpty
                  ? viewModel.lesson.judul
                  : 'Detail Pelajaran Isyarat',
              style: AppTypography.titleLg.copyWith(
                color: AppColors.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Panduan Suara',
            icon: Icon(
              detState.isAudioPromptEnabled ? Icons.volume_up : Icons.volume_off,
              color: detState.isAudioPromptEnabled ? AppColors.primary : AppColors.onSurfaceVariant,
            ),
            onPressed: () => viewModel.toggleAudio(),
          ),
          IconButton(
            tooltip: 'Simpan Bookmark',
            icon: Icon(
              viewModel.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: viewModel.isBookmarked ? AppColors.secondary : AppColors.onSurfaceVariant,
            ),
            onPressed: () => viewModel.toggleBookmark(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Progress Header & Status Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'MODE OFFLINE AKTIF',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.repeat, size: 16, color: AppColors.secondary),
                        const SizedBox(width: 4),
                        Text(
                          'Latihan ${viewModel.currentSignIndex + 1} dari ${viewModel.totalSigns}',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.sm),

              // 2. Interactive Camera Viewport with Live AI Skeleton Tracking
              AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      LiveCameraFeed(
                        isFrontCamera: detState.isFrontCamera,
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.3),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.6),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      CustomPaint(
                        painter: HandSkeletonPainter(
                          skeletonData: detState.currentSkeleton,
                          showBoundingBox: true,
                          isMatched: detState.isGestureMatched,
                        ),
                      ),

                      // Top Floating HUD
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 10,
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1F333A).withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        detState.isGestureMatched ? Icons.check_circle : Icons.radio_button_checked,
                                        size: 16,
                                        color: detState.isGestureMatched
                                            ? AppColors.primaryFixed
                                            : AppColors.secondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Kesesuaian ${(detState.matchPercentage * 100).toInt()}%',
                                        style: AppTypography.labelMd.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1F333A).withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () => viewModel.toggleFlash(),
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(
                                            detState.isFlashOn ? Icons.flash_on : Icons.flash_off,
                                            size: 20,
                                            color: detState.isFlashOn ? AppColors.secondary : Colors.white,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => viewModel.toggleAudio(),
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(
                                            detState.isAudioPromptEnabled ? Icons.volume_up : Icons.volume_off,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => viewModel.switchCamera(),
                                        borderRadius: BorderRadius.circular(AppRadius.pill),
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.flip_camera_ios,
                                            size: 18,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 8),

                            // Target Reference Floating Card
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLowest.withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceContainer,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Stack(
                                      children: [
                                        const Center(
                                          child: Icon(Icons.front_hand, size: 28, color: AppColors.primary),
                                        ),
                                        Positioned(
                                          bottom: 2,
                                          right: 2,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'BISINDO',
                                              style: AppTypography.labelSm.copyWith(
                                                color: Colors.white,
                                                fontSize: 8,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${viewModel.lesson.kategori} • Praktik Gerak',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          currentSign.label,
                                          style: AppTypography.titleMd.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.onSurface,
                                          ),
                                        ),
                                        Text(
                                          currentSign.deskripsiGerakan.isNotEmpty
                                              ? currentSign.deskripsiGerakan
                                              : 'Sentuh area dagu dengan ujung jari, lalu ayunkan telapak ke depan.',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.help_outline, color: AppColors.primary),
                                    onPressed: () {
                                      CameraPermissionDialog.show(context);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Assistive Directional Hint Arrow
                      if (!detState.isGestureMatched)
                        Positioned(
                          bottom: 45,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.arrow_upward, size: 32, color: AppColors.secondaryFixedDim),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Text(
                                    'Ayunkan ke depan',
                                    style: AppTypography.labelSm.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Bottom Camera Bar Telemetry
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.8),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.radar, size: 16, color: AppColors.primaryFixed),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Pelacakan Aktif: Tangan Kanan',
                                    style: AppTypography.labelMd.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  'FPS: ${detState.fps}',
                                  style: AppTypography.labelSm.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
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
              ),

              const SizedBox(height: AppSpacing.sm),

              // 3. Real-Time Recognition Success Feedback Banner
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: detState.isGestureMatched ? AppColors.primary : AppColors.secondary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            detState.isGestureMatched ? Icons.task_alt : Icons.hourglass_top,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                detState.feedbackMessage,
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                detState.comparisonDetail,
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.bolt, size: 16, color: AppColors.onSecondaryContainer),
                              const SizedBox(width: 2),
                              Text(
                                '+25 XP',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSecondaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Comparative Visual Feedback Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.model_training, size: 18, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                'Tangan terbuka penuh • Kemiringan 15°',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.sync_alt, size: 14, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  'Bandingkan',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // 4. Primary Interactive Action Buttons
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                  elevation: 2,
                ),
                onPressed: () {
                  if (viewModel.hasNext) {
                    viewModel.nextSign();
                  } else {
                    final evalResult = viewModel.generateEvaluationResult();
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => PracticeResultView(evaluation: evalResult),
                      ),
                    );
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      viewModel.hasNext ? 'Lanjut Gerakan Berikutnya' : 'Selesai & Lihat Skor 🎉',
                      style: AppTypography.labelLg.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      viewModel.hasNext ? Icons.arrow_forward : Icons.emoji_events,
                      size: 20,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.outlineVariant),
                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                      ),
                      icon: const Icon(Icons.replay, size: 18),
                      label: Text(
                        'Coba Ulangi',
                        style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => viewModel.retryCurrentSign(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        foregroundColor: AppColors.onSurfaceVariant,
                        side: const BorderSide(color: AppColors.outlineVariant),
                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                      ),
                      icon: const Icon(Icons.videocam, size: 18),
                      label: Text(
                        'Rekam Contoh',
                        style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.w600),
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Contoh video gestur tutor BISINDO diputar.'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
