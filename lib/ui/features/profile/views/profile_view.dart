import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/user_profile_stats.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/core/widgets/notification_bottom_sheet.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';
import 'package:isyarat/ui/features/profile/views/badges_view.dart';
import 'package:isyarat/ui/features/profile/views/settings_view.dart';

class ProfileView extends StatelessWidget {
  final VoidCallback? onSignOut;

  const ProfileView({super.key, this.onSignOut});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ProfileViewModel>(
      create: (ctx) {
        DictionaryRepository? dictRepo;
        try {
          dictRepo = ctx.read<DictionaryRepository>();
        } catch (_) {}
        UserRepository? userRepo;
        try {
          userRepo = ctx.read<UserRepository>();
        } catch (_) {}
        LessonRepository? lessonRepo;
        try {
          lessonRepo = ctx.read<LessonRepository>();
        } catch (_) {}
        SupabaseService? supabase;
        try {
          supabase = ctx.read<SupabaseService>();
        } catch (_) {}
        return ProfileViewModel(
          authRepository: ctx.read<AuthRepository>(),
          storageService: ctx.read<LocalStorageService>(),
          dictionaryRepository: dictRepo,
          userRepository: userRepo,
          lessonRepository: lessonRepo,
          supabaseService: supabase,
        );
      },
      child: _ProfileContent(onSignOut: onSignOut),
    );
  }
}

class _ProfileContent extends StatelessWidget {
  final VoidCallback? onSignOut;

  const _ProfileContent({this.onSignOut});

  void _showLogoutDialog(BuildContext context, ProfileViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda dapat masuk kembali kapan saja untuk melanjutkan kemajuan belajar BISINDO Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await vm.signOut();
              onSignOut?.call();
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

  void _openSettings(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsView()));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final stats = vm.stats;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: AppSpacing.margin,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                'KONEKSIBI',
                style: AppTypography.labelSm.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Profil & Statistik',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.headlineMd,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Pengaturan',
            onPressed: () => _openSettings(context),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_none),
            tooltip: 'Notifikasi',
            onPressed: () => showNotificationsModal(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.margin,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Top Profile Card
            _buildProfileCard(context, vm, stats),
            const SizedBox(height: AppSpacing.md),

            // 2. Quick Stats Grid (4 Bento Cards)
            _buildQuickStatsGrid(context, stats),
            const SizedBox(height: AppSpacing.md),

            // 3. Weekly Activity & Bar Chart
            _buildWeeklyActivitySection(context, stats),
            const SizedBox(height: AppSpacing.md),

            // 4. Mastery Progress by Dialect & Category
            _buildMasterySection(context, stats),
            const SizedBox(height: AppSpacing.md),

            // 5. Badges & Achievements
            _buildBadgesSection(context, vm, stats),
            const SizedBox(height: AppSpacing.md),

            // 6. Quick Settings & Accessibility
            _buildQuickSettingsSection(context, vm),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(
    BuildContext context,
    ProfileViewModel vm,
    UserProfileStats stats,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle glow in corner
          Positioned(
            top: -20,
            right: -20,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryFixed.withValues(alpha: 0.3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar with Level Badge
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.surfaceContainer,
                          child: const Icon(
                            Icons.person,
                            size: 44,
                            color: AppColors.primary,
                          ),
                        ),
                        Positioned(
                          bottom: -2,
                          right: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified,
                                  size: 11,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  'Lv. ${stats.level}',
                                  style: AppTypography.labelSm.copyWith(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  vm.displayName,
                                  style: AppTypography.headlineMd,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryFixed,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star,
                                      size: 12,
                                      color: AppColors.primaryDark,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'Pro',
                                      style: AppTypography.labelSm.copyWith(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          // Tampilkan email akun yang sebenarnya, bukan
                          // handle buatan dari getter handleText
                          // (dulu: '@muse.test2.koneksibi.id' — awalan
                          // email + '.id' buatan, bukan alamat email).
                          Text(
                            vm.emailText,
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                size: 12,
                                color: AppColors.outline,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                stats.joinDateText,
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.settings_outlined),
                      tooltip: 'Pengaturan',
                      onPressed: () => _openSettings(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Honor Title Ribbon
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.tertiaryFixed,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Icon(
                          Icons.military_tech,
                          color: AppColors.tertiary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GELAR KEHORMATAN',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              stats.honorTitle,
                              style: AppTypography.titleMd,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 2),
                          ],
                        ),
                        child: Text(
                          stats.tier,
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                          ),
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
    );
  }

  Widget _buildQuickStatsGrid(BuildContext context, UserProfileStats stats) {
    // Di layar lebar (web), grid 2 kolom membuat tiap kartu sangat lebar
    // dan tinggi (rasio tetap) — isinya sedikit di atas dan bawah, tengahnya
    // kotak putih kosong. Di layar lebar pakai 4 kolom supaya kartu tetap
    // proporsional seperti di HP.
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 640;
        return GridView.count(
      crossAxisCount: wide ? 4 : 2,
      crossAxisSpacing: AppSpacing.sm,
      mainAxisSpacing: AppSpacing.sm,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      // Tinggi tetap, bukan dari lebar layar: childAspectRatio membuat
      // tinggi sel = lebar ÷ rasio, jadi di layar lebar kartu setinggi
      // ~316 px padahal isinya cuma ~120 px (kosong ~62%). Dengan
      // mainAxisExtent, tinggi kartu selalu ~132 px di layar apa pun.
      mainAxisExtent: 132,
      children: [
        // 1. Total XP
        _metricCard(
          icon: Icons.bolt,
          iconColor: AppColors.secondary,
          iconBg: AppColors.secondaryFixed,
          badgeLabel: stats.weekRank,
          badgeColor: AppColors.secondaryFixed,
          badgeTextColor: AppColors.secondaryDeep,
          valueText: '${stats.totalXp}',
          valueUnit: 'XP',
          titleText: 'Total Pengalaman',
        ),

        // 2. Streak
        _metricCard(
          icon: Icons.local_fire_department,
          iconColor: AppColors.secondary,
          iconBg: AppColors.secondaryFixed,
          badgeLabel: stats.streakRecord,
          badgeColor: AppColors.surfaceContainer,
          badgeTextColor: AppColors.onSurfaceVariant,
          valueText: '${stats.streakDays} Hari',
          valueColor: AppColors.secondary,
          titleText: 'Streak Belajar',
        ),

        // 3. Mastered Signs
        _metricCard(
          icon: Icons.sign_language,
          iconColor: AppColors.primary,
          iconBg: AppColors.primaryFixed,
          badgeLabel: 'Kamus',
          badgeColor: AppColors.primaryContainer,
          badgeTextColor: AppColors.primaryDark,
          valueText: '${stats.masteredSignsCount}',
          valueUnit: 'Kata',
          titleText: '${stats.masteredSignsCount} Kata BISINDO',
        ),

        // 4. AI Camera Accuracy
        _metricCard(
          icon: Icons.center_focus_strong,
          iconColor: AppColors.tertiary,
          iconBg: AppColors.tertiaryFixed,
          badgeLabel: 'AI Sensor',
          badgeColor: AppColors.tertiaryFixed,
          badgeTextColor: AppColors.tertiary,
          valueText: '${stats.cameraAccuracy}%',
          valueColor: AppColors.primary,
          titleText: 'Presisi Gestur Kamera',
        ),
      ],
        );
      },
    );
  }

  Widget _metricCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String badgeLabel,
    required Color badgeColor,
    required Color badgeTextColor,
    required String valueText,
    String? valueUnit,
    Color? valueColor,
    required String titleText,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        // Rapat ke atas: sebelumnya spaceBetween mendorong nilai ke
        // bawah kartu, jadi kartu yang tinggi (layar lebar) terlihat
        // kosong di tengahnya.
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badgeLabel,
                  style: AppTypography.labelSm.copyWith(
                    color: badgeTextColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    valueText,
                    style: AppTypography.headlineMd.copyWith(
                      color: valueColor ?? AppColors.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (valueUnit != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      valueUnit,
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                titleText,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyActivitySection(
    BuildContext context,
    UserProfileStats stats,
  ) {
    return Container(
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AKTIVITAS MINGGUAN',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('Waktu Belajar', style: AppTypography.titleLg),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    stats.weeklyStudyDuration,
                    style: AppTypography.headlineMd.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    stats.dailyTarget,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Bar Chart Container
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Target Harian',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    // Jangan tulis "Terpenuhi" kalau target belum tercapai:
                    // sebelumnya label ini hardcode, jadi akun baru dengan
                    // aktivitas 0 menit pun terlihat sudah memenuhi target.
                    // stats.dailyTargetMet dihitung dari sesi belajar nyata
                    // (false kalau tidak ada sesi hari ini).
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: stats.dailyTargetMet
                                ? AppColors.primary
                                : AppColors.outline,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          stats.dailyTargetMet
                              ? 'Terpenuhi'
                              : 'Belum Terpenuhi',
                          style: AppTypography.labelSm.copyWith(
                            color: stats.dailyTargetMet
                                ? AppColors.primary
                                : AppColors.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 120,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: stats.weeklyActivity.map((day) {
                      final isToday = day.isToday;
                      final barColor = isToday
                          ? AppColors.secondaryContainer
                          : AppColors.primary;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isToday)
                            Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(bottom: 2),
                              decoration: const BoxDecoration(
                                color: AppColors.secondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          Container(
                            width: 24,
                            height: ((120 - 30) * day.percentage.clamp(0.1, 1.0)).toDouble(),
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            day.dayLabel,
                            style: AppTypography.labelSm.copyWith(
                              color: isToday
                                  ? AppColors.secondary
                                  : AppColors.onSurfaceVariant,
                              fontWeight: isToday
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Motivational Banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified, color: AppColors.primary, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    stats.streakBannerMotivation,
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Label akurasi yang jujur dari angkanya: 0 / belum ada data tidak boleh
  /// dibilang "Sangat Baik". Sebelumnya teks ini hardcode walau akurasi 0%,
  /// sehingga tampil "0%" berdampingan dengan "Sangat Baik".
  static String _accuracyLabel(int percent) {
    if (percent <= 0) return 'Belum ada data akurasi gerakan';
    if (percent >= 80) return 'Tingkat kelancaran gestur: Sangat Baik';
    if (percent >= 60) return 'Tingkat kelancaran gestur: Baik';
    if (percent >= 40) return 'Tingkat kelancaran gestur: Cukup';
    return 'Tingkat kelancaran gestur: Perlu latihan';
  }

  Widget _buildMasterySection(BuildContext context, UserProfileStats stats) {
    return Container(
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
              Text('Penguasaan Isyarat', style: AppTypography.titleLg),
              Text(
                stats.masteryTierLabel,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // BISINDO Main Progress Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'BISINDO (Bahasa Isyarat Indonesia)',
                style: AppTypography.labelLg.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${stats.bisindoMasteryPercentage}%',
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: stats.bisindoMasteryPercentage / 100,
              backgroundColor: AppColors.surfaceContainer,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
              minHeight: 10,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Fokus utama komunitas Teman Tuli di Indonesia untuk interaksi natural & ekspresif.',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
              fontWeight: FontWeight.normal,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3 Category Mini Bento Cards — judulnya NAMA MODUL yang benar,
          // bukan label lain: 'Alfabet Jari' = modul Abjad,
          // 'Angka Dasar' = modul Angka, 'Sapaan & Ungkapan' = modul Sapaan
          // (kategori 'Percakapan' di database). Sebelumnya kartu kedua
          // berjudul 'Sehari-hari' padahal menampilkan persen modul Angka,
          // jadi Sapaan 100% tidak mengubahnya; kartu ketiga berjudul
          // 'Percakapan Tuli' padahal menampilkan persen modul Sapaan.
          Row(
            children: [
              Expanded(
                child: _categoryProgressCard(
                  title: 'Alfabet Jari',
                  percentage: stats.fingerAlphabetPercentage,
                  statusText: 'Kuasai',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _categoryProgressCard(
                  title: 'Angka Dasar',
                  percentage: stats.dailySignPercentage,
                  statusText: 'Lancar',
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _categoryProgressCard(
                  title: 'Sapaan & Ungkapan',
                  percentage: stats.deafConversationPercentage,
                  statusText: 'Latihan',
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Accuracy Tile
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.psychology,
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Akurasi Gerak & Ekspresi',
                        style: AppTypography.labelMd.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _accuracyLabel(stats.movementAccuracyPercentage),
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${stats.movementAccuracyPercentage}%',
                    style: AppTypography.labelSm.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryProgressCard({
    required String title,
    required int percentage,
    required String statusText,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
              fontWeight: FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '$percentage%',
            style: AppTypography.titleMd.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            statusText,
            style: AppTypography.labelSm.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgesSection(BuildContext context, ProfileViewModel vm, UserProfileStats stats) {
    // Grid menampilkan lencana terbuka yang dipilih tampil PLUS lencana
    // yang masih terkunci (ronde 8): lencana terkunci tampil sebagai
    // penanda — nama + syarat tetap terlihat, digelapkan + ikon gembok
    // — supaya pengguna tahu dari halaman Profil lencana apa saja yang
    // belum didapat. Sebelumnya grid hanya berisi lencana terbuka, jadi
    // lencana terkunci tidak bisa dikenali namanya di sini. Lencana
    // terbuka yang disembunyikan pengguna tetap tidak tampil.
    final gridBadges = [
      ...stats.badges,
      ...stats.allBadges.where((b) => !b.isUnlocked),
    ];
    return Container(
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
                child: Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Lencana & Prestasi',
                          style: AppTypography.titleLg,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${stats.unlockedBadgesCount} / ${stats.totalBadgesCount}',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                key: const Key('btn_badges_see_all'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BadgesView(viewModel: vm),
                    ),
                  );
                },
                child: Text(
                  'Lihat Semua',
                  maxLines: 1,
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (gridBadges.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                'Belum ada lencana yang ditampilkan di profil.\nBuka "Lihat Semua" untuk memilih lencana yang ingin kamu tampilkan.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            )
          else
            // Di layar lebar, 2 kolom membuat tiap sel sangat lebar dan
            // tinggi (rasio tetap) — isinya sedikit di atas, tengahnya
            // kotak kosong yang besar. Di layar lebar pakai 4 kolom
            // supaya kartu tetap proporsional seperti di HP (pola yang
            // sama dengan grid statistik cepat di atas).
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 640;
                return GridView.builder(
                  itemCount: gridBadges.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: wide ? 4 : 2,
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisSpacing: AppSpacing.sm,
                    // Tinggi tetap, bukan dari lebar layar: childAspectRatio
                    // membuat tinggi sel = lebar ÷ rasio — di layar lebar
                    // sel setinggi ~339 px padahal isinya cuma ~134 px
                    // (kosong ~61%). Ronde 8 sempat mengubah rasio ke
                    // arah yang salah (1.15 → 1.35 = sel makin tinggi).
                    // Ronde 10: 150 -> 136 px. Isi kartu paling tinggi
                    // 130 px (padding 16 + ikon 36 + jeda 8 + judul
                    // 2 baris 40 + jeda 2 + deskripsi 2 baris 28), jadi
                    // 136 px masih muat dengan sisa 6 px — kartu yang
                    // isinya 1 baris tetap menyisakan ruang kosong,
                    // tapi jauh lebih sedikit dari sebelumnya.
                    mainAxisExtent: 136,
                  ),
                  itemBuilder: (ctx, index) {
                    return _badgeItem(gridBadges[index]);
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _badgeItem(AchievementBadge badge) {
    IconData iconData = Icons.emoji_events;
    Color iconColor = AppColors.secondary;
    Color iconBg = AppColors.secondaryFixed;

    switch (badge.iconName) {
      case 'speed':
        iconData = Icons.speed;
        iconColor = AppColors.secondary;
        iconBg = AppColors.secondaryFixed;
        break;
      case 'photo_camera':
        iconData = Icons.photo_camera;
        iconColor = AppColors.primary;
        iconBg = AppColors.surfaceContainerHigh;
        break;
      case 'diversity_1':
        iconData = Icons.diversity_1;
        iconColor = AppColors.primary;
        iconBg = AppColors.primaryFixed;
        break;
      case 'event_available':
        iconData = Icons.event_available;
        iconColor = AppColors.secondary;
        iconBg = AppColors.secondaryFixedDim;
        break;
      case 'flag':
        iconData = Icons.flag;
        iconColor = const Color(0xFFB45309);
        iconBg = const Color(0xFFFFEDD5);
        break;
      case 'bookmark':
        iconData = Icons.bookmark;
        iconColor = const Color(0xFFB45309);
        iconBg = const Color(0xFFFFEDD5);
        break;
      case 'verified':
        iconData = Icons.verified;
        iconColor = const Color(0xFF64748B);
        iconBg = const Color(0xFFF1F5F9);
        break;
      case 'spellcheck':
        iconData = Icons.spellcheck;
        iconColor = const Color(0xFF64748B);
        iconBg = const Color(0xFFF1F5F9);
        break;
      case 'local_fire_department':
        iconData = Icons.local_fire_department;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'travel_explore':
        iconData = Icons.travel_explore;
        iconColor = const Color(0xFF64748B);
        iconBg = const Color(0xFFF1F5F9);
        break;
      case 'school':
        iconData = Icons.school;
        iconColor = const Color(0xFF64748B);
        iconBg = const Color(0xFFF1F5F9);
        break;
      case 'timer':
        iconData = Icons.timer;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'forum':
        iconData = Icons.forum;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'dark_mode':
        iconData = Icons.dark_mode;
        iconColor = const Color(0xFFB45309);
        iconBg = const Color(0xFFFFEDD5);
        break;
      case 'wb_sunny':
        iconData = Icons.wb_sunny;
        iconColor = const Color(0xFFB45309);
        iconBg = const Color(0xFFFFEDD5);
        break;
      case 'military_tech':
        iconData = Icons.military_tech;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'star':
        iconData = Icons.star;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'book':
        iconData = Icons.book;
        iconColor = AppColors.primary;
        iconBg = AppColors.primaryContainer;
        break;
      case 'smile':
        iconData = Icons.sentiment_satisfied_alt;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'check':
        iconData = Icons.check_circle;
        iconColor = AppColors.primary;
        iconBg = AppColors.primaryContainer;
        break;
      case 'trophy':
        iconData = Icons.emoji_events;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      case 'translate':
        iconData = Icons.translate;
        iconColor = AppColors.primary;
        iconBg = AppColors.primaryContainer;
        break;
      case 'flame':
        iconData = Icons.local_fire_department;
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        break;
      default:
        iconData = Icons.emoji_events;
        iconColor = AppColors.secondary;
        iconBg = AppColors.secondaryFixed;
    }

    // Lencana terkunci (ronde 8): nama + deskripsi/syarat TETAP
    // tampil — digelapkan + ikon gembok + label 'Terkunci' — supaya
    // pengguna tahu lencana apa yang belum didapat dan apa syaratnya.
    // Sebelumnya _badgeItem tidak punya tampilan terkunci sama sekali.
    final locked = !badge.isUnlocked;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: locked
            ? AppColors.surfaceContainer
            : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: locked
            ? Border.all(color: AppColors.outlineVariant)
            : null,
      ),
      // Jangan pakai spaceBetween: kalau isi lebih tinggi dari sel,
      // teks di bawah (judul + deskripsi) terdorong ke tepi bawah
      // dan terpotong. Isi disusun dari atas dengan jarak tetap,
      // supaya judul lencana selalu terlihat.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: locked
                      ? AppColors.surfaceContainerHigh
                      : iconBg,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  locked ? Icons.lock_outline : iconData,
                  color: locked ? AppColors.outline : iconColor,
                  size: 20,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: locked
                      ? AppColors.surfaceContainerHigh
                      : AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  locked ? 'Terkunci' : badge.tier,
                  style: AppTypography.labelSm.copyWith(
                    color: locked
                        ? AppColors.onSurfaceVariant
                        : iconColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                badge.title,
                style: AppTypography.labelLg.copyWith(
                  fontWeight: FontWeight.bold,
                  color: locked ? AppColors.onSurfaceVariant : null,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                badge.description,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.normal,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickSettingsSection(BuildContext context, ProfileViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pengaturan & Aksesibilitas', style: AppTypography.titleLg),
          const SizedBox(height: AppSpacing.sm),

          // 1. Kamus Offline
          _quickSettingTile(
            icon: Icons.download_for_offline_outlined,
            title: 'Kamus Offline',
            subtitle: 'Belum diunduh',
            trailing: TextButton(
              onPressed: () => _openSettings(context),
              child: const Text('Kelola'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 2. Pengingat Harian (Switch)
          _quickSettingTile(
            icon: Icons.alarm,
            title: 'Pengingat Harian',
            subtitle: vm.settings.dailyReminderEnabled
                ? 'Aktif • Pukul 19:30 WIB'
                : 'Tidak aktif',
            trailing: Switch(
              value: vm.settings.dailyReminderEnabled,
              activeThumbColor: AppColors.primary,
              onChanged: (val) => vm.toggleDailyReminder(val),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // 3. Tangan Dominan
          _quickSettingTile(
            icon: Icons.front_hand_outlined,
            title: 'Tangan Dominan',
            subtitle: vm.settings.dominantHand == 'kiri'
                ? 'Kamera disesuaikan tangan kiri'
                : 'Kamera disesuaikan tangan kanan',
            trailing: SizedBox(
              height: 36,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  textStyle: AppTypography.labelMd,
                  selectedBackgroundColor: AppColors.primaryContainer,
                  selectedForegroundColor: AppColors.primary,
                  foregroundColor: AppColors.onSurfaceVariant,
                ),
                segments: const [
                  ButtonSegment(
                    value: 'kanan',
                    label: Text('Kanan', maxLines: 1),
                  ),
                  ButtonSegment(
                    value: 'kiri',
                    label: Text('Kiri', maxLines: 1),
                  ),
                ],
                selected: {
                  vm.settings.dominantHand == 'kiri' ? 'kiri' : 'kanan',
                },
                onSelectionChanged: (val) {
                  if (val.isNotEmpty) vm.setDominantHand(val.first);
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Logout Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.logout, color: AppColors.error),
              label: const Text(
                'Keluar dari Akun',
                style: TextStyle(color: AppColors.error),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.errorContainer),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: () => _showLogoutDialog(context, vm),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLg.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            trailing,
          ],
        ),
      ),
    );
  }
}
