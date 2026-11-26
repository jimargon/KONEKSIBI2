import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/repositories/auth_repository.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/widgets/component_preview_view.dart';
import 'ui/core/widgets/main_shell_view.dart';
import 'ui/features/auth/views/auth_view.dart';
import 'ui/features/onboarding/views/onboarding_view.dart';

class IsyaratApp extends StatefulWidget {
  const IsyaratApp({super.key});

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
/// 1. Jika belum melihat Onboarding -> OnboardingView
/// 2. Jika sudah Onboarding tapi belum Login -> AuthView
/// 3. Jika sudah Login -> MainShellView (Beranda Aplikasi)
class AppRootGate extends StatefulWidget {
  final VoidCallback onOpenPreview;

  const AppRootGate({
    super.key,
    required this.onOpenPreview,
  });

  @override
  State<AppRootGate> createState() => _AppRootGateState();
}

class _AppRootGateState extends State<AppRootGate> {
  @override
  Widget build(BuildContext context) {
    final authRepo = context.watch<AuthRepository>();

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
