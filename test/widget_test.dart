import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/app.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/di/injection.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('IsyaratApp renders OnboardingView initially for fresh installation', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageService(prefs);
    final apiClient = ApiClient();

    await tester.pumpWidget(
      AppInjection(
        localStorageService: storage,
        apiClient: apiClient,
        child: const IsyaratApp(),
      ),
    );

    // Initial Gate shows OnboardingView
    expect(find.text('KONEKSIBI'), findsOneWidget);
    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('Belajar Bahasa Isyarat Lebih Mudah & Mandiri'), findsOneWidget);
    expect(find.text('100% Offline & Menjaga Privasi Kamera Anda'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);
  });

  testWidgets('MainShellView renders LessonListView and 4-tab navigation when authenticated', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'key_has_seen_onboarding': true,
      'key_current_user': '{"id":"1","nama":"Surya","email":"surya@test.com","passwordHash":"","dibuatPada":"2026-11-02T10:00:00.000Z"}',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageService(prefs);
    final apiClient = ApiClient();

    await tester.pumpWidget(
      AppInjection(
        localStorageService: storage,
        apiClient: apiClient,
        child: const IsyaratApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // When logged in, renders MainShellView with LessonListView
    expect(find.text('KONEKSIBI'), findsOneWidget);
    expect(find.text('Halo, Surya! 👋'), findsOneWidget);
    expect(find.text('Kategori Materi Belajar'), findsOneWidget);

    // Verify 4-tab bottom navigation
    expect(find.text('Belajar'), findsWidgets);
    expect(find.text('Penerjemah'), findsWidgets);
    expect(find.text('Kamus'), findsWidgets);
    expect(find.text('Profil'), findsWidgets);
  });

  test('Design tokens AppColors conform to Stitch palette', () {
    expect(AppColors.primary, const Color(0xFF0F9D94));
    expect(AppColors.secondary, const Color(0xFFFF8A3D));
    expect(AppColors.onSurface, const Color(0xFF091E25));
    expect(AppColors.detectionOverlayAccent, const Color(0xFF00F2DE));
  });
}
