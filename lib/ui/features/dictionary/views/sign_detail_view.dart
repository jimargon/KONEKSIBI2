import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../domain/models/sign.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../view_models/sign_detail_view_model.dart';

/// Layar Detail Kamus Isyarat BISINDO (Stitch Screen ID: 4bbca56b92a7458dbf3927a749474e2e)
class SignDetailView extends StatefulWidget {
  final Sign sign;
  final VoidCallback? onOpenPracticeCamera;

  const SignDetailView({
    super.key,
    required this.sign,
    this.onOpenPracticeCamera,
  });

  @override
  State<SignDetailView> createState() => _SignDetailViewState();
}

class _SignDetailViewState extends State<SignDetailView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SignDetailViewModel>().init(widget.sign);
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SignDetailViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Detail Kamus Isyarat',
          style: AppTypography.titleLg.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: Icon(
              viewModel.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: viewModel.isBookmarked ? AppColors.secondary : AppColors.onSurfaceVariant,
            ),
            tooltip: 'Simpan Kosakata',
            onPressed: () => viewModel.toggleBookmark(),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Tautan isyarat "${widget.sign.label}" disalin.')),
              );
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
                    // 1. Word Header Card
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.verified, size: 16, color: AppColors.primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        'BISINDO Standar Nasional',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.sign.label.toUpperCase(),
                                    style: AppTypography.headlineLg.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.volume_up, color: AppColors.primary),
                                    tooltip: 'Pengucapan Suara',
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Audio: ${widget.sign.label}'),
                                          duration: const Duration(seconds: 1),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.slow_motion_video, color: AppColors.secondary),
                                    tooltip: 'Putar Lambat',
                                    onPressed: () {
                                      viewModel.setSpeed('0.5x');
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              _buildPillTag('Ungkapan Sosial', Icons.diversity_3, AppColors.primary),
                              _buildPillTag('Tingkat: Pemula', Icons.workspace_premium, AppColors.secondary),
                              _buildPillTag('Kamera AI Siap', Icons.camera_alt, AppColors.primaryDark),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 2. Gesture Media Viewport Container
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.onSurface.withValues(alpha: 0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Video canvas with Skeleton overlay
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                AspectRatio(
                                  aspectRatio: 4 / 3,
                                  child: Container(
                                    color: Colors.black87,
                                    child: Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.diagonal3Values(
                                        viewModel.isMirrored ? -1.0 : 1.0,
                                        1.0,
                                        1.0,
                                      ),
                                      child: widget.sign.gambarUrl.isNotEmpty
                                          ? Image.network(
                                              widget.sign.gambarUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) =>
                                                  _buildMediaPlaceholder(widget.sign),
                                            )
                                          : _buildMediaPlaceholder(widget.sign),
                                    ),
                                  ),
                                ),

                                // Top overlay badges
                                Positioned(
                                  top: 10,
                                  left: 12,
                                  right: 12,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.65),
                                          borderRadius: BorderRadius.circular(AppRadius.pill),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: const BoxDecoration(
                                                color: AppColors.secondary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Tutor Terverifikasi',
                                              style: AppTypography.labelSm.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      ActionChip(
                                        avatar: const Icon(Icons.flip, size: 16, color: Colors.white),
                                        label: Text(
                                          viewModel.isMirrored ? 'Mode Normal' : 'Mode Cermin',
                                          style: AppTypography.labelSm.copyWith(color: Colors.white),
                                        ),
                                        backgroundColor: Colors.black.withValues(alpha: 0.65),
                                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                                        onPressed: () => viewModel.toggleMirror(),
                                      ),
                                    ],
                                  ),
                                ),

                                // Live tracking skeleton points overlay
                                Positioned(
                                  bottom: 12,
                                  left: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            IconButton(
                                              icon: Icon(
                                                viewModel.isPlaying ? Icons.pause : Icons.play_arrow,
                                                color: Colors.white,
                                              ),
                                              onPressed: () => viewModel.togglePlay(),
                                            ),
                                            Text(
                                              '00:01 / 00:03',
                                              style: AppTypography.labelSm.copyWith(color: Colors.white70),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          children: ['0.5x', '0.75x', '1.0x'].map((spd) {
                                            final isSelected = viewModel.speed == spd;
                                            return GestureDetector(
                                              onTap: () => viewModel.setSpeed(spd),
                                              child: Container(
                                                margin: const EdgeInsets.only(left: 4),
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: isSelected ? AppColors.primary : Colors.transparent,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  spd,
                                                  style: AppTypography.labelSm.copyWith(
                                                    color: isSelected ? Colors.white : Colors.white70,
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                                  ),
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Perspective Selector
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Row(
                              children: [
                                Text(
                                  'Sudut Pandang:',
                                  style: AppTypography.labelMd.copyWith(color: AppColors.onSurfaceVariant),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: ['Sudut Depan', 'Sudut Samping (45°)', 'POV Orang Pertama'].map((angle) {
                                        final isSel = viewModel.perspective == angle;
                                        return Padding(
                                          padding: const EdgeInsets.only(right: 6),
                                          child: ChoiceChip(
                                            label: Text(angle),
                                            selected: isSel,
                                            selectedColor: AppColors.primary,
                                            backgroundColor: AppColors.surfaceContainerLow,
                                            labelStyle: AppTypography.labelSm.copyWith(
                                              color: isSel ? AppColors.onPrimary : AppColors.onSurface,
                                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                            ),
                                            shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                                            onSelected: (_) => viewModel.setPerspective(angle),
                                          ),
                                        );
                                      }).toList(),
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

                    // 3. Cultural & Linguistic Context (Teman Tuli Note)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.auto_awesome, size: 20, color: AppColors.primary),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Catatan Budaya Komunitas Tuli',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Dalam percakapan BISINDO, ekspresi wajah (non-manual marker) memiliki bobot gramatikal setara dengan ketepatan posisi jari. Senyum tulus dan tatapan hangat menegaskan rasa terima kasih yang jujur.',
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 4. Step-by-Step Movement Breakdown
                    Text(
                      'Langkah Gerakan BISINDO',
                      style: AppTypography.titleMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildMovementCard(
                      step: 1,
                      phase: 'Fase 1: Posisi Awal',
                      detail:
                          'Tempelkan ujung jemari tangan dominan secara rileks dekat dagu atau dada atas, dengan telapak menghadap ke dalam.',
                      hint: 'Bentuk tangan: Terbuka rileks (Open Palm 5)',
                    ),
                    const SizedBox(height: 8),
                    _buildMovementCard(
                      step: 2,
                      phase: 'Fase 2: Arah & Lintasan Gerakan',
                      detail:
                          'Gerakkan tangan secara halus dan luwes mengarah ke depan menjauhi tubuh menuju lawan bicara.',
                      hint: 'Arah: Maju linear 20–30 cm ke depan',
                    ),
                    const SizedBox(height: 8),
                    _buildMovementCard(
                      step: 3,
                      phase: 'Fase 3: Ekspresi Wajah (Non-Manual)',
                      detail:
                          'Sertakan senyuman ramah dan sedikit anggukan kepala bersamaan saat tangan bergerak maju.',
                      hint: 'Kunci: Kontak mata teduh + senyum santun',
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // 5. Contextual Sentence Examples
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
                              Text(
                                'Contoh Kalimat BISINDO',
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const Icon(Icons.forum_outlined, color: AppColors.primary, size: 20),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '“SAYA TERIMA KASIH KAMU BANTU”',
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Artinya: “Terima kasih sudah membantuku.”',
                                  style: AppTypography.bodyMd.copyWith(
                                    fontStyle: FontStyle.italic,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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
              child: Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: 'Latih di Kamera AI',
                      icon: Icons.videocam,
                      onPressed: widget.onOpenPracticeCamera ??
                          () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Membuka modul deteksi kamera AI untuk isyarat ini...'),
                              ),
                            );
                          },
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

  Widget _buildMovementCard({
    required int step,
    required String phase,
    required String detail,
    required String hint,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary,
            child: Text(
              '$step',
              style: AppTypography.labelSm.copyWith(
                color: AppColors.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phase,
                  style: AppTypography.titleMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  hint,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Placeholder netral untuk media player jika gambar belum ada atau luring
  Widget _buildMediaPlaceholder(Sign sign) {
    final initial = sign.label.trim().isNotEmpty
        ? sign.label.trim().substring(0, 1).toUpperCase()
        : '?';
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryFixed,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ilustrasi Gerak BISINDO: ${sign.label}',
            style: AppTypography.bodyMd.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
