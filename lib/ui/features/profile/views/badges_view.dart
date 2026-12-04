import 'package:flutter/material.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import '../../../../domain/models/user_profile_stats.dart';
import '../view_models/profile_view_model.dart';

/// Halaman khusus untuk melihat seluruh koleksi lencana prestasi (yang didapat & terkunci)
/// serta mengatur fitur toggle lencana mana yang ditampilkan pada profil utama.
class BadgesView extends StatefulWidget {
  final ProfileViewModel viewModel;

  const BadgesView({super.key, required this.viewModel});

  @override
  State<BadgesView> createState() => _BadgesViewState();
}

class _BadgesViewState extends State<BadgesView> {
  int _selectedFilterIndex = 0; // 0: Semua, 1: Didapat, 2: Terkunci

  IconData _getBadgeIcon(String iconName) {
    switch (iconName) {
      case 'speed':
        return Icons.speed;
      case 'photo_camera':
        return Icons.photo_camera;
      case 'diversity_1':
        return Icons.diversity_1;
      case 'event_available':
        return Icons.event_available;
      case 'flag':
        return Icons.flag;
      case 'bookmark':
        return Icons.bookmark;
      case 'verified':
        return Icons.verified;
      case 'spellcheck':
        return Icons.spellcheck;
      case 'local_fire_department':
        return Icons.local_fire_department;
      case 'travel_explore':
        return Icons.travel_explore;
      case 'school':
        return Icons.school;
      case 'timer':
        return Icons.timer;
      case 'forum':
        return Icons.forum;
      case 'dark_mode':
        return Icons.dark_mode;
      case 'wb_sunny':
        return Icons.wb_sunny;
      case 'military_tech':
        return Icons.military_tech;
      case 'star':
        return Icons.star;
      case 'book':
        return Icons.book;
      case 'smile':
        return Icons.sentiment_satisfied_alt;
      case 'check':
        return Icons.check_circle;
      case 'trophy':
        return Icons.emoji_events;
      case 'translate':
        return Icons.translate;
      case 'flame':
        return Icons.local_fire_department;
      default:
        return Icons.emoji_events;
    }
  }

  Color _getTierColor(String tier) {
    switch (tier.toLowerCase()) {
      case 'emas':
        return const Color(0xFFD97706); // Amber Gold
      case 'perak':
        return const Color(0xFF64748B); // Slate Silver
      case 'perunggu':
      default:
        return const Color(0xFFB45309); // Bronze Orange
    }
  }

  Color _getTierBgColor(String tier) {
    switch (tier.toLowerCase()) {
      case 'emas':
        return const Color(0xFFFEF3C7);
      case 'perak':
        return const Color(0xFFF1F5F9);
      case 'perunggu':
      default:
        return const Color(0xFFFFEDD5);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.viewModel,
      builder: (context, _) {
        final stats = widget.viewModel.stats;
        final allBadges = stats.allBadges;
        final unlockedBadges = allBadges.where((b) => b.isUnlocked).toList();
        final lockedBadges = allBadges.where((b) => !b.isUnlocked).toList();

        List<AchievementBadge> filteredBadges;
        if (_selectedFilterIndex == 1) {
          filteredBadges = unlockedBadges;
        } else if (_selectedFilterIndex == 2) {
          filteredBadges = lockedBadges;
        } else {
          filteredBadges = allBadges;
        }

        final double progress = allBadges.isEmpty
            ? 0.0
            : (unlockedBadges.length / allBadges.length).clamp(0.0, 1.0);

        return Scaffold(
          backgroundColor: AppColors.surface,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              'Lencana Prestasi',
              style: AppTypography.titleMd.copyWith(
                color: AppColors.onSurface,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
          ),
          body: Column(
            children: [
              // 1. Kartu Header Progres Lencana
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryContainer.withValues(alpha: 0.8),
                        AppColors.surfaceContainerHigh,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: AppColors.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xs),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: const Icon(
                                  Icons.emoji_events,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                'Koleksi Lencana',
                                style: AppTypography.titleMd.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              '${unlockedBadges.length} / ${allBadges.length} Terbuka',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: AppColors.surfaceContainerLowest,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Pilih lencana yang ingin kamu tampilkan di profil utama dengan mengaktifkan tombol sakelar.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 2. Tab Filter Kategori (Semua, Didapat, Terkunci)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    _filterChip(
                      index: 0,
                      label: 'Semua (${allBadges.length})',
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _filterChip(
                      index: 1,
                      label: 'Didapat (${unlockedBadges.length})',
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _filterChip(
                      index: 2,
                      label: 'Terkunci (${lockedBadges.length})',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // 3. Daftar Kartu Lencana
              Expanded(
                child: filteredBadges.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.military_tech_outlined,
                              size: 48,
                              color: AppColors.outline,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Tidak ada lencana pada kategori ini',
                              style: AppTypography.bodyMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        itemCount: filteredBadges.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final badge = filteredBadges[index];
                          return _buildBadgeCard(badge);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip({required int index, required String label}) {
    final isSelected = _selectedFilterIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilterIndex = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : AppColors.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.labelSm.copyWith(
              color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBadgeCard(AchievementBadge badge) {
    final tierColor = _getTierColor(badge.tier);
    final tierBgColor = _getTierBgColor(badge.tier);
    final iconData = _getBadgeIcon(badge.iconName);

    return InkWell(
      onTap: () => _showBadgeDetailDialog(badge),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: badge.isUnlocked
              ? AppColors.surfaceContainerLow
              : AppColors.surfaceContainerLowest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: badge.isUnlocked
                ? tierColor.withValues(alpha: 0.3)
                : AppColors.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            // Ikon Lencana
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: badge.isUnlocked ? tierBgColor : AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: badge.isUnlocked ? tierColor : AppColors.outlineVariant,
                  width: 1.5,
                ),
              ),
              child: Icon(
                badge.isUnlocked ? iconData : Icons.lock_outline,
                color: badge.isUnlocked ? tierColor : AppColors.outline,
                size: 26,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),

            // Judul, Deskripsi, dan Tier
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          badge.title,
                          style: AppTypography.titleMd.copyWith(
                            fontWeight: FontWeight.bold,
                            color: badge.isUnlocked
                                ? AppColors.onSurface
                                : AppColors.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: badge.isUnlocked
                              ? tierBgColor
                              : AppColors.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          badge.tier,
                          style: AppTypography.labelSm.copyWith(
                            color: badge.isUnlocked
                                ? tierColor
                                : AppColors.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    badge.description,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),

            // Kontrol: Switch Tampilkan di Profil (jika terbuka) atau gembok (jika terkunci)
            if (badge.isUnlocked)
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Transform.scale(
                    scale: 0.8,
                    child: Switch(
                      key: Key('toggle_badge_${badge.id}'),
                      value: badge.isDisplayed,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) {
                        widget.viewModel.toggleBadgeVisibility(badge.id, val);
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              val
                                  ? 'Lencana "${badge.title}" ditampilkan di profil'
                                  : 'Lencana "${badge.title}" disembunyikan dari profil',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  ),
                  Text(
                    badge.isDisplayed ? 'Ditampilkan' : 'Disembunyikan',
                    style: AppTypography.labelSm.copyWith(
                      color: badge.isDisplayed
                          ? AppColors.primary
                          : AppColors.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight:
                          badge.isDisplayed ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock,
                      size: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Terkunci',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 11,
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

  void _showBadgeDetailDialog(AchievementBadge badge) {
    final tierColor = _getTierColor(badge.tier);
    final tierBgColor = _getTierBgColor(badge.tier);
    final iconData = _getBadgeIcon(badge.iconName);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        contentPadding: const EdgeInsets.all(AppSpacing.lg),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: badge.isUnlocked ? tierBgColor : AppColors.surfaceContainer,
                shape: BoxShape.circle,
                border: Border.all(
                  color: badge.isUnlocked ? tierColor : AppColors.outlineVariant,
                  width: 2,
                ),
              ),
              child: Icon(
                badge.isUnlocked ? iconData : Icons.lock_outline,
                color: badge.isUnlocked ? tierColor : AppColors.outline,
                size: 36,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              badge.title,
              textAlign: TextAlign.center,
              style: AppTypography.titleMd.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: tierBgColor,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                'Tingkat ${badge.tier}',
                style: AppTypography.labelSm.copyWith(
                  color: tierColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              badge.description,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                badge.isUnlocked
                    ? (badge.isDisplayed
                        ? 'Status: Terbuka • Ditampilkan pada profil'
                        : 'Status: Terbuka • Disembunyikan dari profil')
                    : 'Status: Terkunci • Selesaikan misi untuk membukanya',
                textAlign: TextAlign.center,
                style: AppTypography.labelSm.copyWith(
                  color: badge.isUnlocked ? AppColors.primary : AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}
