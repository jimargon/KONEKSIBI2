import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/services/local_storage_service.dart';
import '../../../../domain/models/lesson.dart';
import '../../../../domain/models/user.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/notification_bottom_sheet.dart';
import '../../auth/view_models/auth_view_model.dart';
import '../../quiz/views/quiz_view.dart';
import '../view_models/lesson_list_view_model.dart';
import 'lesson_detail_view.dart';

/// Layar Beranda Kategori Belajar (Stitch Screen ID: 564f4fb5f8464bd181d77472e0e79340)
class LessonListView extends StatefulWidget {
  final VoidCallback? onOpenPractice;
  final VoidCallback? onOpenProfile;

  const LessonListView({
    super.key,
    this.onOpenPractice,
    this.onOpenProfile,
  });

  @override
  State<LessonListView> createState() => _LessonListViewState();
}

class _LessonListViewState extends State<LessonListView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LessonListViewModel>().fetchLessons();
    });
  }

  int _resolveStreak(BuildContext context) {
    // Streak dari Supabase (satu sumber kebenaran dengan Profil).
    // Sebelumnya memakai streak lokal SharedPreferences yang tidak
    // pernah diperbarui oleh recordStudyDay, sehingga Beranda
    // menampilkan 0 Hari walau Profil menampilkan 1 Hari.
    try {
      final vm = Provider.of<LessonListViewModel>(context, listen: false);
      if (vm.streakLoaded) return vm.streakDays;
    } catch (_) {}
    try {
      final storage = Provider.of<LocalStorageService>(context, listen: true);
      return storage.getDailyStreak();
    } catch (_) {
      return 0;
    }
  }

  User? _resolveUser(BuildContext context) {
    try {
      final authVm = Provider.of<AuthViewModel>(context, listen: true);
      if (authVm.currentUser != null) return authVm.currentUser;
    } catch (_) {}

    try {
      final authRepo = Provider.of<AuthRepository>(context, listen: true);
      if (authRepo.currentUser != null) return authRepo.currentUser;
    } catch (_) {}

    try {
      final storage = Provider.of<LocalStorageService>(context, listen: true);
      final user = storage.getUser();
      if (user != null) return user.toDomain();
    } catch (_) {}

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LessonListViewModel>();
    final user = _resolveUser(context);
    final rawName = user?.nama.trim();
    final greetingName = (rawName != null && rawName.isNotEmpty) ? rawName.split(' ').first : 'Surya';
    final userInitial = (rawName != null && rawName.isNotEmpty) ? rawName[0].toUpperCase() : 'S';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.front_hand, size: 18, color: AppColors.onPrimary),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KONEKSIBI',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  'Belajar',
                  style: AppTypography.titleLg.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            tooltip: 'Pemberitahuan',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => showNotificationsModal(context),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Tooltip(
              message: 'Profil & Statistik',
              child: InkResponse(
                onTap: widget.onOpenProfile,
                radius: 24,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.primaryFixed,
                    child: Text(
                      userInitial,
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => viewModel.fetchLessons(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Greeting & Daily Progress Hero Bento
                _buildDailyProgressBento(context, viewModel, greetingName: greetingName),

                const SizedBox(height: AppSpacing.md),

                // 2. Quick Continue Card (Tactile Gradient Action)
                _buildQuickContinueCard(context, viewModel),

                const SizedBox(height: AppSpacing.md),

                // 3. Tantangan Kuis Harian BISINDO (Akses Kuis Langsung & Menonjol)
                _buildDailyQuizChallengeCard(context, viewModel),

                const SizedBox(height: AppSpacing.lg),

                // 4. Category Filter Header & Chips
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Kategori Materi Belajar',
                      style: AppTypography.titleLg.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      '${viewModel.filteredLessons.length} Topik',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: viewModel.categories.map((cat) {
                      final isSelected = viewModel.selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => viewModel.setCategory(cat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primary : AppColors.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  cat == 'Semua'
                                      ? Icons.apps
                                      : cat == 'Dasar'
                                          ? Icons.text_fields
                                          : cat == 'Sapaan'
                                              ? Icons.sentiment_satisfied_alt
                                              : Icons.forum_outlined,
                                  size: 16,
                                  color: isSelected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  cat,
                                  style: AppTypography.labelMd.copyWith(
                                    color: isSelected ? AppColors.onPrimary : AppColors.onSurfaceVariant,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 4. Category Learning Cards List
                if (viewModel.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                  )
                else if (viewModel.filteredLessons.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        'Belum ada materi untuk kategori ini.',
                        style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ),
                  )
                else
                  ...viewModel.filteredLessons.map((lesson) => _buildLessonCard(context, lesson, viewModel)),

                const SizedBox(height: AppSpacing.md),

                // 5. Floating Recommendation / AI Camera Practice Mini Banner
                _buildPracticeMiniBanner(context),

                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDailyProgressBento(
    BuildContext context,
    LessonListViewModel vm, {
    String greetingName = 'Surya',
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $greetingName! 👋',
                      style: AppTypography.headlineMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Mari lanjutkan latihan isyaratmu hari ini.',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.secondaryFixed,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department, size: 18, color: AppColors.secondary),
                    const SizedBox(width: 4),
                    Text(
                      '${_resolveStreak(context)} Hari',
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
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Target Harian Latihan',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    RichText(
                      text: TextSpan(
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                        // Menit hari ini (live, sumber yang sama
                        // dengan Profil) / target harian 15 menit.
                        // Sebelumnya selalu tampil '0 / 15 Menit'.
                        // Selama data belum dimuat (headerLoaded false),
                        // tampilkan '…' — jangan angka 0, supaya sesaat
                        // setelah reload tidak terlihat seperti ke-reset.
                        children: [
                          TextSpan(
                            text: vm.headerLoaded
                                ? '${vm.todayStudyMinutes} '
                                : '… ',
                          ),
                          TextSpan(
                            text: '/ ${vm.dailyTargetMinutes} Menit',
                            style: const TextStyle(
                              color: AppColors.outline,
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: (vm.todayStudyMinutes / vm.dailyTargetMinutes)
                        .clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppColors.surfaceContainerHighest,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      // Selama data belum dimuat, jangan tulis
                      // "15 menit lagi" (angka awal) — tulis sedang
                      // memuat, supaya tidak terlihat seperti ke-reset.
                      !vm.headerLoaded
                          ? 'Memuat progres hari ini…'
                          : vm.todayStudyMinutes >= vm.dailyTargetMinutes
                              ? 'Target harian tercapai!'
                              : '${vm.dailyTargetMinutes - vm.todayStudyMinutes} menit lagi menuju target harian!',
                      style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
                    ),
                    Text(
                      '+50 XP',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickContinueCard(BuildContext context, LessonListViewModel vm) {
    // Kartu menunjuk pelajaran pertama yang BELUM selesai; kalau
    // semua modul sudah selesai, kartu disembunyikan. Sebelumnya
    // kartu selalu menunjuk pelajaran pertama (Abjad) walau sudah
    // 100% "Tuntas", dengan label 'SEDANG BERJALAN' yang ditulis
    // tetap.
    final activeLesson = vm.activeLesson;
    if (activeLesson == null) return const SizedBox.shrink();
    final progress = vm.activeLessonProgress;
    // Nomor modul dari urutan pelajaran di database (Abjad 1,
    // Angka 2, Sapaan 3); kalau urutannya 0, pakai posisi di daftar.
    final moduleNumber = activeLesson.urutan > 0
        ? activeLesson.urutan
        : vm.lessons.indexOf(activeLesson) + 1;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.tertiary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      // Label diturunkan dari progres, bukan ditulis
                      // tetap: modul yang ditunjuk kartu ini selalu
                      // belum selesai, jadi labelnya 'SEDANG
                      // BERJALAN'; kalau progresnya 1.0, 'TUNTAS ✓'.
                      progress >= 1.0 ? 'TUNTAS ✓' : 'SEDANG BERJALAN',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Bab $moduleNumber • Modul $moduleNumber',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.primaryFixed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Icon(Icons.front_hand, size: 36, color: AppColors.onPrimary),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeLesson.judul,
                      style: AppTypography.titleLg.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Latih keluwesan gestur tangan BISINDO',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onPrimary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(Radius.circular(99)),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.secondaryFixedDim),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${(progress * 100).toInt()}%',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.secondaryFixed,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.touch_app, size: 16, color: Colors.white70),
                  const SizedBox(width: 4),
                  Text(
                    '${activeLesson.signs.length} Variasi Gerakan',
                    style: AppTypography.labelSm.copyWith(color: Colors.white70),
                  ),
                ],
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  backgroundColor: AppColors.secondary,
                  foregroundColor: AppColors.onSecondary,
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillRadius),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LessonDetailView(lesson: activeLesson),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lanjutkan',
                      style: AppTypography.labelMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.play_arrow, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyQuizChallengeCard(
      BuildContext context, LessonListViewModel viewModel) {
    // Status jujur kuis harian hari ini (ronde 8): kalau sudah
    // dikerjakan hari ini, kartu menampilkan skornya dan tombolnya
    // jadi "Latihan Lagi" — bukan berpura-pura itu percobaan pertama.
    // Pengulangan di hari yang sama adalah latihan dan TIDAK menambah
    // XP (aturan di _finishQuiz); catatan itu ditulis di bawah tombol.
    final doneToday = viewModel.hasDoneDailyQuizToday;
    final todayScore = viewModel.dailyQuizTodayScore ?? 0;
    final todayTotal = viewModel.dailyQuizTodayTotal ?? 0;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Warna teks + ikon: cokelat gelap (onSecondaryContainer),
                    // bukan oranye (secondary). Sebelumnya teks dan ikon
                    // memakai secondary 0xFFFF8A3D di atas latar
                    // secondaryContainer 0xFFFE893C — dua oranye yang
                    // nyaris identik, jadi tulisan "KUIS HARIAN" tidak
                    // terlihat sama sekali (pill oranye polos).
                    const Icon(Icons.stars_rounded,
                        size: 14, color: AppColors.onSecondaryContainer),
                    const SizedBox(width: 4),
                    Text(
                      // Dipersingkat jadi 'KUIS HARIAN' supaya selalu tampil
                      // utuh — sebelumnya label panjang 'TANTANGAN KUIS HARI
                      // INI' kadang terpotong / tidak tampil di lebar kecil.
                      'KUIS HARIAN',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSecondaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    // Jujur: +10 XP diberikan PER jawaban benar (14/15 =
                    // +140 XP), bukan +10 XP untuk seluruh kuis. Sebelumnya
                    // label ini menulis "+10 XP" saja.
                    '+10 XP / jawaban benar',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.psychology_alt_outlined,
                  size: 30,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kuis Pemahaman BISINDO',
                      style: AppTypography.titleMd.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Uji pemahaman visual dan tebak isyarat tangan untuk melipatgandakan XP belajarmu!',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (doneToday)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Sudah selesai hari ini \u2022 Skor $todayScore/$todayTotal',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: Icon(
                doneToday
                    ? Icons.replay_rounded
                    : Icons.play_circle_fill_rounded,
                size: 20,
              ),
              label: Text(
                // Selama status hari ini belum dimuat, jangan tulis
                // "Mulai Kuis Sekarang" (nilai awal) — tombol
                // dinonaktifkan dengan label "Memuat…" sampai data tiba.
                !viewModel.headerLoaded
                    ? 'Memuat…'
                    : doneToday
                        ? 'Latihan Lagi'
                        : 'Mulai Kuis Sekarang',
                style: AppTypography.labelMd.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.onSecondary,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.secondary,
                foregroundColor: AppColors.onSecondary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                elevation: 0,
              ),
              onPressed: !viewModel.headerLoaded
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const QuizView(
                            chapterTitle: 'Tantangan Harian',
                            lessonId: 'daily_quiz_1',
                          ),
                        ),
                      );
                    },
            ),
          ),
          if (doneToday) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 14,
                  color: AppColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pengulangan hari ini adalah latihan \u2014 tidak menambah XP.',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLessonCard(BuildContext context, Lesson lesson, [LessonListViewModel? vm]) {
    final progress = vm != null
        ? vm.getProgressForLesson(lesson)
        : (lesson.isCompleted ? 1.0 : 0.0);
    final isDone = lesson.isCompleted || progress >= 1.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LessonDetailView(lesson: lesson),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.onSurface.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: lesson.kategori == 'Abjad'
                            ? AppColors.surfaceContainer
                            : lesson.kategori == 'Angka'
                                ? AppColors.secondaryFixed.withValues(alpha: 0.5)
                                : AppColors.tertiaryFixed.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        lesson.kategori == 'Abjad'
                            ? Icons.front_hand
                            : lesson.kategori == 'Angka'
                                ? Icons.pin
                                : Icons.handshake,
                        size: 28,
                        color: lesson.kategori == 'Angka' ? AppColors.secondary : AppColors.primary,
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
                                  lesson.judul,
                                  style: AppTypography.titleMd.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.onSurface,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isDone
                                      ? AppColors.tertiaryContainer
                                      : (progress > 0.5
                                          ? AppColors.surfaceContainerHigh
                                          : AppColors.secondaryFixed),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  isDone ? 'Tuntas ✓' : (progress > 0.5 ? 'Selesai Sebagian' : 'Dalam Proses'),
                                  style: AppTypography.labelSm.copyWith(
                                    color: isDone
                                        ? AppColors.onTertiary
                                        : (progress > 0.5 ? AppColors.onSurfaceVariant : AppColors.onSecondaryFixed),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sistem isyarat BISINDO materi ${lesson.kategori.toLowerCase()}',
                            style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${lesson.signs.length} Isyarat',
                                style: AppTypography.labelSm.copyWith(color: AppColors.onSurfaceVariant),
                              ),
                              Text(
                                '${(progress * 100).toInt()}%',
                                style: AppTypography.labelSm.copyWith(
                                  color: isDone ? AppColors.primary : AppColors.secondary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: AppColors.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDone ? AppColors.tertiaryContainer : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Tombol kuis yang jelas di tiap kartu modul, supaya
                // tidak hanya bisa dibuka lewat ikon kecil di halaman
                // pelajaran (penguji sebelumnya tidak menemukannya).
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
                            chapterTitle: lesson.judul,
                            lessonId: lesson.id,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPracticeMiniBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.photo_camera_front, color: AppColors.onSecondary, size: 26),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LATIHAN INTERAKTIF',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Praktik Kamera AI',
                  style: AppTypography.titleMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSurface,
                  ),
                ),
                Text(
                  'Uji keluwesan gesture langsung di kamera',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward, color: AppColors.primary),
            onPressed: widget.onOpenPractice,
          ),
        ],
      ),
    );
  }
}
