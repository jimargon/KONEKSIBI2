import 'package:flutter/material.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/primary_button.dart';
import 'package:isyarat/ui/core/widgets/secondary_button.dart';

/// Dialog Bottom Sheet Izin Kamera & Privasi (Stitch Screen 1777f6337daa4181acb626108359b3eb).
/// Menjelaskan izin kamera dan privasi dengan jujur: belum ada model deteksi
/// yang terpasang, video tidak dikirim ke mana pun dan tidak disimpan.
class CameraPermissionDialog extends StatelessWidget {
  final VoidCallback onGrantPermission;
  final VoidCallback? onDismiss;

  const CameraPermissionDialog({
    super.key,
    required this.onGrantPermission,
    this.onDismiss,
  });

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CameraPermissionDialog(
        onGrantPermission: () => Navigator.of(ctx).pop(true),
        onDismiss: () => Navigator.of(ctx).pop(false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.bottomSheetRadius,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: Column(
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.outlineSoft,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header dismiss row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Keamanan & Aksesibilitas',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onDismiss ?? () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close, size: 18, color: AppColors.onSurfaceVariant),
                  label: Text(
                    'Nanti Saja',
                    style: AppTypography.labelMd.copyWith(color: AppColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),

          // Content body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero sensor demo card
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        // Privacy badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified_user, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                'Privasi Kamera Terjaga',
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Center camera & landmark graphic pod
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLowest,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.15),
                                blurRadius: 16,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: const Center(
                            child: Icon(Icons.front_hand, size: 44, color: AppColors.primary),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.videocam, size: 14, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                'Sensor Kamera Depan • 60 FPS Landmarking',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // Headline & Description
                  Text(
                    'Izinkan Akses Kamera untuk Deteksi Isyarat AI',
                    style: AppTypography.headlineMd.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aplikasi Isyarat membutuhkan akses kamera depan agar AI dapat mendeteksi, membaca artikulasi 21 sendi jari, dan mengevaluasi bahasa isyarat BISINDO secara instan tanpa jeda.',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  Text(
                    'PRINSIP TRANSPARANSI & KEAMANAN DATA',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Jujur: belum ada model isyarat yang terpasang, jadi
                  // kamera belum bisa membaca gerakan tangan. Sebelumnya
                  // ketiga kartu ini mengklaim pemrosesan lokal 100%,
                  // pembacaan koordinat gestur real-time, dan pengenalan
                  // tangan kiri/kanan — padahal deteksi belum berjalan.
                  _buildTrustCard(
                    icon: Icons.security,
                    iconBg: AppColors.primaryFixed,
                    iconColor: AppColors.primaryDark,
                    title: 'Pemrosesan Lokal Belum Tersedia',
                    desc: 'Belum ada model isyarat yang terpasang, jadi kamera belum bisa membaca gerakan tangan. Video dari kamera tidak dikirim ke server mana pun.',
                  ),
                  const SizedBox(height: 8),
                  _buildTrustCard(
                    icon: Icons.no_photography,
                    iconBg: AppColors.secondaryFixed,
                    iconColor: AppColors.onSecondaryFixed,
                    title: 'Tidak Ada Rekaman Disimpan',
                    desc: 'Kamera hanya menampilkan gambar untuk latihan posisi tangan. Tidak ada video atau foto yang disimpan di perangkat ini.',
                  ),
                  const SizedBox(height: 8),
                  _buildTrustCard(
                    icon: Icons.front_hand,
                    iconBg: AppColors.surfaceContainerHigh,
                    iconColor: AppColors.primary,
                    title: 'Deteksi Isyarat Belum Tersedia',
                    desc: 'Pengenalan isyarat otomatis belum bisa berjalan karena belum ada model yang terpasang. Latihan posisi tangan tetap bisa dilakukan dengan panduan di layar.',
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // OS Permission Preview Simulator
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.info_outline, size: 16, color: AppColors.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Text(
                              'Simulasi Tampilan Dialog Sistem HP',
                              style: AppTypography.labelMd.copyWith(color: AppColors.onSurfaceVariant),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.front_hand, size: 16, color: AppColors.onPrimary),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Aplikasi Isyarat',
                                    style: AppTypography.labelLg.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Izinkan Isyarat mengambil gambar dan merekam video?',
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Saat aplikasi digunakan',
                                          style: AppTypography.labelLg.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          'Rekomendasi untuk latihan isyarat lancar',
                                          style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
                                        ),
                                      ],
                                    ),
                                    const Icon(Icons.check_circle, color: AppColors.primary, size: 20),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  PrimaryButton(
                    label: 'Izinkan Akses Kamera',
                    icon: Icons.videocam,
                    onPressed: onGrantPermission,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SecondaryButton(
                    label: 'Pelajari Kebijakan Privasi Kami',
                    icon: Icons.policy,
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Video dari kamera tidak dikirim ke server mana pun dan tidak disimpan.'),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Anda dapat mengubah atau mencabut izin ini kapan saja melalui menu Pengaturan Aksesibilitas di aplikasi maupun setelan perangkat Anda.',
                    textAlign: TextAlign.center,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrustCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String desc,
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.titleMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
