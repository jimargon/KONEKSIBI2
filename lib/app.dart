import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/repositories/auth_repository.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/widgets/component_preview_view.dart';
import 'ui/core/widgets/main_shell_view.dart';
import 'ui/features/auth/views/auth_view.dart';
import 'ui/features/auth/views/reset_password_view.dart';
import 'ui/features/onboarding/views/onboarding_view.dart';

class IsyaratApp extends StatefulWidget {
  /// True bila aplikasi dibuka dari tautan reset kata sandi email
  /// dan sesi pemulihannya sudah ditegakkan di main.dart.
  final bool mulaiDariReset;

  /// True bila tautan reset kedaluwarsa/tidak bisa dipakai di
  /// browser ini, supaya gerbang memberi tahu minta tautan baru.
  final bool tautanResetKedaluwarsa;

  const IsyaratApp({
    super.key,
    this.mulaiDariReset = false,
    this.tautanResetKedaluwarsa = false,
  });

  @override
  State<IsyaratApp> createState() => _IsyaratAppState();
}

class _IsyaratAppState extends State<IsyaratApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KONEKSIBI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: AppRootGate(
        mulaiDariReset: widget.mulaiDariReset,
        tautanResetKedaluwarsa: widget.tautanResetKedaluwarsa,
        onOpenPreview: () {
          Navigator.of(context).pushNamed('/preview');
        },
      ),
      routes: {
        '/preview': (context) => ComponentPreviewView(
              currentThemeMode: _themeMode,
              onToggleTheme: _toggleTheme,
            ),
      },
    );
  }
}

/// Root Gate yang menentukan alur navigasi awal:
/// 1. Jika pengguna membuka tautan reset kata sandi dari email
///    -> ResetPasswordView (formulir kata sandi baru)
/// 2. Jika belum melihat Onboarding -> OnboardingView
/// 3. Jika sudah Onboarding tapi belum Login -> AuthView
/// 4. Jika sudah Login -> MainShellView (Beranda Aplikasi)
class AppRootGate extends StatefulWidget {
  final VoidCallback onOpenPreview;
  final bool mulaiDariReset;
  final bool tautanResetKedaluwarsa;

  const AppRootGate({
    super.key,
    required this.onOpenPreview,
    this.mulaiDariReset = false,
    this.tautanResetKedaluwarsa = false,
  });

  @override
  State<AppRootGate> createState() => _AppRootGateState();
}

class _AppRootGateState extends State<AppRootGate> {
  StreamSubscription<void>? _recoverySubscription;

  /// True saat sesi pemulihan dari tautan email aktif dan kata
  /// sandi baru belum disimpan. Sesi pemulihan membuat pengguna
  /// terlihat sudah masuk, jadi formulir ini harus didahulukan
  /// sebelum Beranda.
  bool _showResetPassword = false;

  @override
  void initState() {
    super.initState();
    // Tanda dari main.dart: tautan reset sudah ditangkap dan sesi
    // pemulihannya ditegakkan sebelum gerbang ini dibuat, jadi
    // formulir kata sandi baru langsung tampil.
    _showResetPassword = widget.mulaiDariReset;
    final authRepo = context.read<AuthRepository>();
    _recoverySubscription = authRepo.onPasswordRecovery.listen((_) {
      if (mounted) {
        setState(() => _showResetPassword = true);
      }
    });

    // Cadangan bila peristiwa passwordRecovery terlewat karena
    // sesi dari URL sudah diproses sebelum pendengar terpasang:
    // tautan reset Supabase membawa type=recovery di alamat web.
    if (kIsWeb && Uri.base.fragment.contains('type=recovery')) {
      _showResetPassword = true;
    }

    // Tautan kedaluwarsa/tidak valid: Supabase mengembalikan
    // pengguna dengan error di alamat web (mis. otp_expired).
    // Beri tahu dengan jujur dan arahkan meminta tautan baru.
    if (widget.tautanResetKedaluwarsa ||
        (kIsWeb &&
            (Uri.base.fragment.contains('error_code=otp_expired') ||
                Uri.base.query.contains('error_code=otp_expired') ||
                Uri.base.fragment.contains('error=access_denied')))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Tautan Sudah Kedaluwarsa'),
            content: const Text(
              'Tautan reset kata sandi itu sudah kedaluwarsa atau tidak valid. Minta tautan baru lewat "Lupa Kata Sandi?" di halaman masuk.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _recoverySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authRepo = context.watch<AuthRepository>();

    if (_showResetPassword) {
      return ResetPasswordView(
        onSuccess: () {
          setState(() => _showResetPassword = false);
        },
        onCancel: () async {
          // Keluar dari sesi pemulihan supaya pengguna kembali
          // ke halaman masuk dan bisa meminta tautan baru.
          await authRepo.signOut();
          if (mounted) {
            setState(() => _showResetPassword = false);
          }
        },
      );
    }

    if (!authRepo.hasSeenOnboarding) {
      return OnboardingView(
        onFinish: () {
          setState(() {});
        },
      );
    }

    if (!authRepo.isLoggedIn) {
      return AuthView(
        onAuthSuccess: () {
          setState(() {});
        },
      );
    }

    return MainShellView(
      onSignOut: () {
        setState(() {});
      },
      onOpenPreview: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ComponentPreviewView(
              currentThemeMode: Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.dark
                  : ThemeMode.light,
              onToggleTheme: (_) {},
            ),
          ),
        );
      },
    );
  }
}
