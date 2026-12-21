import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_button.dart';
import '../view_models/auth_view_model.dart';

/// Layar Login & Registrasi Isyarat (Stitch Screen ID: 230d4ab8c3c7478aa02b072c47c6825d)
/// Guest mode dihilangkan sesuai kesepakatan: login / registrasi wajib.
class AuthView extends StatefulWidget {
  final VoidCallback onAuthSuccess;

  const AuthView({
    super.key,
    required this.onAuthSuccess,
  });

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _namaController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _namaController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Dialog "Lupa Kata Sandi?" (17 Desember 2026): pengguna
  /// mengisi email, aplikasi mengirim tautan reset lewat
  /// Supabase Auth. Kolom email terisi otomatis dari kolom email
  /// halaman masuk bila sudah diisi. Pesan hasil sengaja tidak
  /// memastikan email itu terdaftar atau tidak.
  Future<void> _showForgotPasswordDialog(BuildContext context) async {
    final viewModel = context.read<AuthViewModel>();
    final sent = await showDialog<bool>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
        onSend: (email) => viewModel.requestPasswordReset(email: email),
      ),
    );
    if (sent == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bila email itu terdaftar, tautan reset kata sandi sudah dikirim. Periksa kotak masukmu.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AuthViewModel>();
    final isLogin = viewModel.currentTab == AuthTab.login;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.sm),

              // 1. Top Header: Brand Pill
              // (Ikon aksesibilitas mati di pojok kanan atas dihapus
              // 17 Desember 2026 atas keputusan Azis; ruang kosong
              // selebar tombol lama dipertahankan supaya pill merek
              // tetap di tengah.)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (Navigator.of(context).canPop())
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: AppColors.primary),
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  else
                    const SizedBox(width: 48),

                  // Brand Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.onSurface.withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Image.asset(
                            'assets/images/koneksibi_logo.png',
                            width: 22,
                            height: 22,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.front_hand,
                              size: 18,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'KONEKSIBI',
                          style: AppTypography.titleMd.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryFixed,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'BISINDO',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 48),
                ],
              ),

              const SizedBox(height: AppSpacing.lg),

              // 2. Welcome Hero Section
              Row(
                children: [
                  Text(
                    'Selamat Datang',
                    style: AppTypography.headlineLg.copyWith(
                      color: AppColors.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('👋', style: TextStyle(fontSize: 24)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Masuk untuk simpan progres belajar dan sinkronisasi kamus isyaratmu.',
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // 3. Community Banner Visual Pill
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.onSurface.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.group,
                        color: AppColors.secondaryDeep,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurface,
                            height: 1.35,
                          ),
                          children: const [
                            TextSpan(text: 'Ruang belajar ramah untuk '),
                            TextSpan(
                              text: 'Teman Tuli',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            TextSpan(text: ' & '),
                            TextSpan(
                              text: 'Teman Dengar',
                              style: TextStyle(
                                color: AppColors.secondary,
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

              const SizedBox(height: AppSpacing.lg),

              // 4. Segmented Tab Switcher (M3 Style)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => viewModel.setTab(AuthTab.login),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isLogin ? AppColors.surface : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            boxShadow: isLogin
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.login,
                                size: 18,
                                color: isLogin ? AppColors.primary : AppColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Masuk',
                                style: AppTypography.labelLg.copyWith(
                                  color: isLogin ? AppColors.primary : AppColors.onSurfaceVariant,
                                  fontWeight: isLogin ? FontWeight.bold : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => viewModel.setTab(AuthTab.register),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !isLogin ? AppColors.surface : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            boxShadow: !isLogin
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.person_add,
                                size: 18,
                                color: !isLogin ? AppColors.primary : AppColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Daftar Baru',
                                style: AppTypography.labelLg.copyWith(
                                  color: !isLogin ? AppColors.primary : AppColors.onSurfaceVariant,
                                  fontWeight: !isLogin ? FontWeight.bold : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.lg),

              // 5. Form Fields
              if (!isLogin) ...[
                // Field: Nama Lengkap
                _buildFieldLabel('Nama Lengkap', isRequired: true),
                const SizedBox(height: 6),
                _buildTextField(
                  controller: _namaController,
                  hint: 'Nama Anda',
                  prefixIcon: Icons.person_outline,
                  keyboardType: TextInputType.name,
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Field: Alamat Email
              _buildFieldLabel('Alamat Email', isRequired: true),
              const SizedBox(height: 6),
              _buildTextField(
                controller: _emailController,
                hint: 'contoh@email.com',
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
              ),

              const SizedBox(height: AppSpacing.md),

              // Field: Kata Sandi
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildFieldLabel('Kata Sandi', isRequired: true),
                  if (isLogin) ...[
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => _showForgotPasswordDialog(context),
                      child: Text(
                        'Lupa Kata Sandi?',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              _buildTextField(
                controller: _passwordController,
                hint: isLogin ? '••••••••' : 'Minimal 8 karakter, ada huruf dan angka',
                prefixIcon: Icons.lock_outline,
                obscureText: viewModel.obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    viewModel.obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: AppColors.outline,
                  ),
                  onPressed: () => viewModel.togglePasswordVisibility(),
                ),
              ),

              if (!isLogin) ...[
                const SizedBox(height: AppSpacing.md),
                _buildFieldLabel('Konfirmasi Kata Sandi', isRequired: true),
                const SizedBox(height: 6),
                _buildTextField(
                  controller: _confirmPasswordController,
                  hint: 'Ulangi kata sandi',
                  prefixIcon: Icons.lock_outline,
                  obscureText: viewModel.obscureConfirmPassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      viewModel.obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppColors.outline,
                    ),
                    onPressed: () => viewModel.toggleConfirmPasswordVisibility(),
                  ),
                ),
              ],

              // Error Message Banner
              if (viewModel.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.error, size: 20),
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

              // 6. Action Button: Masuk Sekarang / Daftar Baru
              PrimaryButton(
                label: isLogin ? 'Masuk Sekarang' : 'Daftar Akun Baru',
                icon: isLogin ? Icons.arrow_forward : Icons.person_add,
                isLoading: viewModel.isLoading,
                onPressed: () async {
                  if (isLogin) {
                    final success = await viewModel.login(
                      email: _emailController.text,
                      password: _passwordController.text,
                    );
                    if (success) {
                      widget.onAuthSuccess();
                    }
                  } else {
                    final success = await viewModel.register(
                      nama: _namaController.text,
                      email: _emailController.text,
                      password: _passwordController.text,
                      confirmPassword: _confirmPasswordController.text,
                    );
                    if (success) {
                      widget.onAuthSuccess();
                    }
                  }
                },
              ),

              const SizedBox(height: AppSpacing.lg),

              // 7. Toggle Link (Belum punya akun? / Sudah punya akun?)
              Center(
                child: GestureDetector(
                  onTap: () {
                    viewModel.setTab(isLogin ? AuthTab.register : AuthTab.login);
                  },
                  child: RichText(
                    text: TextSpan(
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                      children: [
                        TextSpan(
                          text: isLogin ? 'Belum punya akun? ' : 'Sudah punya akun? ',
                        ),
                        TextSpan(
                          text: isLogin ? 'Daftar gratis' : 'Masuk sekarang',
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.xl),

              // 8. Privacy Security Notice Pill (Stitch Footer)
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_clock_outlined, color: AppColors.primary, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Data akunmu tersimpan aman dan hanya dipakai untuk belajar.',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, {bool isRequired = false}) {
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
        if (isRequired) ...[
          // Jarak minimum tetap: baris label kata sandi berada di
          // dalam baris lain (bersama "Lupa Kata Sandi?"), jadi
          // spaceBetween saja runtuh dan "Wajib diisi" menempel
          // pada labelnya (Azis 21 Des 2026).
          const SizedBox(width: 12),
          Text(
            'Wajib diisi',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.outline,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData prefixIcon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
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
        keyboardType: keyboardType,
        style: AppTypography.bodyLg.copyWith(color: AppColors.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppTypography.bodyLg.copyWith(color: AppColors.outlineVariant),
          prefixIcon: Icon(prefixIcon, color: AppColors.outline),
          suffixIcon: suffixIcon,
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
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}

/// Dialog kirim tautan reset kata sandi. Mengembalikan true lewat
/// Navigator.pop bila permintaan terkirim; pesan kesalahan tampil
/// di dalam dialog supaya pengguna bisa langsung memperbaiki.
class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;
  final Future<String?> Function(String email) onSend;

  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.onSend,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _emailController;
  bool _isSending = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    final error = await widget.onSend(_emailController.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSending = false;
        _errorMessage = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Lupa Kata Sandi?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Masukkan email yang dipakai mendaftar. Kami kirim tautan untuk membuat kata sandi baru ke email itu.',
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: AppTypography.bodyLg.copyWith(color: AppColors.onSurface),
            decoration: InputDecoration(
              hintText: 'contoh@email.com',
              hintStyle:
                  AppTypography.bodyLg.copyWith(color: AppColors.outlineVariant),
              prefixIcon: const Icon(Icons.mail_outline, color: AppColors.outline),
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
          if (_errorMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _errorMessage!,
              style: AppTypography.bodyMd.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed:
              _isSending ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isSending ? null : _send,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary,
          ),
          child: _isSending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.onPrimary,
                  ),
                )
              : const Text('Kirim Tautan Reset'),
        ),
      ],
    );
  }
}
