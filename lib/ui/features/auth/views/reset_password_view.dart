import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../view_models/auth_view_model.dart';

/// Formulir kata sandi baru (17 Desember 2026, keputusan Azis).
///
/// Ditampilkan gerbang aplikasi saat pengguna membuka tautan reset
/// kata sandi dari email (peristiwa passwordRecovery dari Supabase
/// Auth). Aturan kata sandinya sama persis dengan pendaftaran:
/// minimal 8 karakter, ada huruf dan angka. Setelah tersimpan,
/// pengguna langsung masuk ke Beranda lewat [onSuccess]. Tombol
/// batal meminta gerbang keluar dari sesi pemulihan dan kembali
/// ke halaman masuk, supaya pengguna bisa meminta tautan baru.
class ResetPasswordView extends StatefulWidget {
  final VoidCallback onSuccess;
  final VoidCallback onCancel;

  const ResetPasswordView({
    super.key,
    required this.onSuccess,
    required this.onCancel,
  });

  @override
  State<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<ResetPasswordView> {
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AuthViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Buat Kata Sandi Baru',
                style: AppTypography.headlineLg.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tautan dari emailmu berhasil dibuka. Buat kata sandi baru untuk akunmu, lalu kamu langsung masuk ke aplikasi.',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              _buildFieldLabel('Kata Sandi Baru'),
              const SizedBox(height: 6),
              _buildTextField(
                controller: _passwordController,
                hint: 'Minimal 8 karakter, ada huruf dan angka',
                obscureText: _obscurePassword,
                onToggleVisibility: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              const SizedBox(height: AppSpacing.md),

              _buildFieldLabel('Konfirmasi Kata Sandi Baru'),
              const SizedBox(height: 6),
              _buildTextField(
                controller: _confirmPasswordController,
                hint: 'Ulangi kata sandi baru',
                obscureText: _obscureConfirmPassword,
                onToggleVisibility: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),

              if (viewModel.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          viewModel.errorMessage!,
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Simpan Kata Sandi Baru',
                icon: Icons.arrow_forward,
                isLoading: viewModel.isLoading,
                onPressed: () async {
                  final success =
                      await viewModel.updatePasswordAfterRecovery(
                    password: _passwordController.text,
                    confirmPassword: _confirmPasswordController.text,
                  );
                  if (success) {
                    widget.onSuccess();
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: TextButton(
                  onPressed: viewModel.isLoading ? null : widget.onCancel,
                  child: Text(
                    'Batal, minta tautan baru',
                    style: AppTypography.labelLg.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.labelLg.copyWith(
            color: AppColors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        // Jarak minimum tetap supaya "Wajib diisi" tidak menempel
        // pada label panjang di layar sempit (Azis 21 Des 2026).
        const SizedBox(width: 12),
        Text(
          'Wajib diisi',
          style: AppTypography.labelSm.copyWith(
            color: AppColors.outline,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
  }) {
    return Container(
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
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        style: AppTypography.bodyLg.copyWith(color: AppColors.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle:
              AppTypography.bodyLg.copyWith(color: AppColors.outlineVariant),
          prefixIcon: const Icon(Icons.lock_outline, color: AppColors.outline),
          suffixIcon: IconButton(
            icon: Icon(
              obscureText
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: AppColors.outline,
            ),
            onPressed: onToggleVisibility,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          filled: true,
          fillColor: AppColors.surfaceContainerLowest,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}
