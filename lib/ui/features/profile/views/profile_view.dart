import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/features/auth/view_models/auth_view_model.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';
import 'package:isyarat/ui/features/profile/views/edit_profile_view.dart';
import 'package:isyarat/ui/features/profile/views/quiz_history_view.dart';

/// Halaman Profil (redesain 10 Des 2026): identitas yang bisa diedit —
/// foto, nama, nomor HP, jenis kelamin — plus penguasaan isyarat per
/// modul. Tanpa XP, level, streak, lencana, waktu belajar, notifikasi,
/// dan pengaturan (dihapus). Email hanya ditampilkan. Tanpa bio.
class ProfileView extends StatelessWidget {
  final VoidCallback? onSignOut;

  const ProfileView({super.key, this.onSignOut});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ProfileViewModel>(
      create: (ctx) {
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
        AuthViewModel? authVm;
        try {
          authVm = ctx.read<AuthViewModel>();
        } catch (_) {}
        return ProfileViewModel(
          authRepository: ctx.read<AuthRepository>(),
          storageService: ctx.read<LocalStorageService>(),
          userRepository: userRepo,
          lessonRepository: lessonRepo,
          supabaseService: supabase,
          authViewModel: authVm,
        );
      },
      child: _ProfileContent(onSignOut: onSignOut),
    );
  }
}

class _ProfileContent extends StatefulWidget {
  final VoidCallback? onSignOut;

  const _ProfileContent({this.onSignOut});

  @override
  State<_ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<_ProfileContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileViewModel>().loadProfile();
    });
  }

  void _showLogoutDialog(BuildContext context, ProfileViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Anda dapat masuk kembali kapan saja untuk melanjutkan belajar BISINDO Anda.',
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
              widget.onSignOut?.call();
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
    final vm = context.watch<ProfileViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Profil Saya',
          style: AppTypography.titleLg.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.onSurface,
          ),
        ),
      ),
      body: vm.isLoading && vm.nama.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.margin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (vm.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHighest,
                        borderRadius:
                            BorderRadius.circular(AppRadius.card),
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
                              vm.errorMessage!,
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
                  _buildIdentityCard(context, vm),
                  const SizedBox(height: AppSpacing.md),
                  _buildCompletenessCard(context, vm),
                  const SizedBox(height: AppSpacing.md),
                  _buildMasteryCard(context, vm),
                  const SizedBox(height: AppSpacing.md),
                  _buildQuizHistoryCard(context, vm),
                  const SizedBox(height: AppSpacing.md),
                  _buildAccountCard(context, vm),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
    );
  }

  Widget _buildIdentityCard(BuildContext context, ProfileViewModel vm) {
    final initial =
        vm.nama.trim().isNotEmpty ? vm.nama.trim()[0].toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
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
          CircleAvatar(
            radius: 44,
            backgroundColor: AppColors.primaryContainer,
            backgroundImage: vm.avatarUrl != null
                ? NetworkImage(vm.avatarUrl!)
                : null,
            child: vm.avatarUrl == null
                ? Text(
                    initial,
                    style: AppTypography.displayLg.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            vm.nama.isNotEmpty ? vm.nama : 'Pengguna Isyarat',
            textAlign: TextAlign.center,
            style: AppTypography.titleLg.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            vm.email,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (vm.joinedText.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              vm.joinedText,
              style: AppTypography.labelMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Ubah Profil'),
            style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary, width: 1.5),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: () {
            Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditProfileView(viewModel: vm),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCompletenessCard(BuildContext context, ProfileViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kelengkapan Profil',
                style: AppTypography.titleMd.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.onSurface,
                ),
              ),
              Text(
                '${vm.completedFields}/${ProfileViewModel.totalProfileFields}',
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: vm.completenessFraction,
              minHeight: 8,
              backgroundColor: AppColors.surfaceContainerHighest,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            vm.isProfileComplete
                ? 'Profil lengkap ✓'
                : 'Belum diisi: ${vm.missingFields.join(', ')}',
            style: AppTypography.labelMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMasteryCard(BuildContext context, ProfileViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Penguasaan Isyarat',
            style: AppTypography.titleMd.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Progres belajar per modul',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildMasteryRow(
            label: 'BISINDO',
            percent: vm.bisindoMastery,
            isTotal: true,
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildMasteryRow(
            label: 'Alfabet Jari',
            percent: vm.fingerAlphabetMastery,
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildMasteryRow(
            label: 'Angka Dasar',
            percent: vm.dailySignMastery,
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildMasteryRow(
            label: 'Sapaan & Ungkapan',
            percent: vm.conversationMastery,
          ),
          if (vm.movementAccuracyPercentage > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                const Icon(
                  Icons.front_hand,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Akurasi Gerakan: ${vm.movementAccuracyPercentage}%',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMasteryRow({
    required String label,
    required int percent,
    bool isTotal = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: (isTotal ? AppTypography.labelMd : AppTypography.bodyMd)
                  .copyWith(
                color: AppColors.onSurface,
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            Text(
              '$percent%',
              style: AppTypography.labelMd.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: isTotal ? 10 : 6,
            backgroundColor: AppColors.surfaceContainerHighest,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizHistoryCard(BuildContext context, ProfileViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Riwayat Kuis',
            style: AppTypography.titleMd.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (vm.quizHistory.isEmpty)
            Text(
              'Belum ada riwayat kuis.',
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            )
          else ...[
            for (var i = 0; i < vm.quizHistory.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              QuizHistoryTile(item: vm.quizHistory[i]),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const QuizHistoryView(),
                  ),
                );
              },
            child: const Text('Lihat Semua Riwayat'),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(BuildContext context, ProfileViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Akun',
            style: AppTypography.titleMd.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(
                Icons.mail_outline,
                size: 20,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email (dari pendaftaran)',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      vm.email,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurface,
                      ),
                    ),
                    Text(
                      'Email tidak bisa diubah.',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Keluar'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            onPressed: () => _showLogoutDialog(context, vm),
            ),
          ),
        ],
      ),
    );
  }
}
