import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/ui/features/auth/view_models/auth_view_model.dart';
import 'package:isyarat/ui/features/auth/views/auth_view.dart';
import 'package:isyarat/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:isyarat/ui/features/onboarding/views/onboarding_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OnboardingViewModel Tests', () {
    late LocalStorageService storage;
    late AuthRepository authRepo;
    late OnboardingViewModel viewModel;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorageService(prefs);
      authRepo = AuthRepository(
        storage: storage,
        apiClient: ApiClient(),
      );
      viewModel = OnboardingViewModel(authRepository: authRepo);
    });

    test('Initial state: slide 0, total 3 slides, not last slide', () {
      expect(viewModel.currentSlide, 0);
      expect(OnboardingViewModel.totalSlides, 3);
      expect(viewModel.isLastSlide, false);
      expect(viewModel.slides.length, 3);
    });

    test('Slide navigation: nextSlide and skipToLast', () {
      expect(viewModel.nextSlide(), true);
      expect(viewModel.currentSlide, 1);
      expect(viewModel.isLastSlide, false);

      expect(viewModel.nextSlide(), true);
      expect(viewModel.currentSlide, 2);
      expect(viewModel.isLastSlide, true);

      // Cannot advance past last slide
      expect(viewModel.nextSlide(), false);
      expect(viewModel.currentSlide, 2);

      // Reset and skip
      viewModel.setSlide(0);
      expect(viewModel.currentSlide, 0);
      viewModel.skipToLast();
      expect(viewModel.currentSlide, 2);
      expect(viewModel.isLastSlide, true);
    });

    test('Completing onboarding persists flag in storage', () async {
      expect(authRepo.hasSeenOnboarding, false);
      await viewModel.completeOnboarding();
      expect(authRepo.hasSeenOnboarding, true);
    });
  });

  group('AuthViewModel Validation & State Tests', () {
    late LocalStorageService storage;
    late AuthRepository authRepo;
    late AuthViewModel viewModel;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorageService(prefs);
      authRepo = AuthRepository(
        storage: storage,
        apiClient: ApiClient(),
      );
      viewModel = AuthViewModel(authRepository: authRepo);
    });

    test('Initial state is Login tab with hidden passwords', () {
      expect(viewModel.currentTab, AuthTab.login);
      expect(viewModel.obscurePassword, true);
      expect(viewModel.obscureConfirmPassword, true);
      expect(viewModel.isLoading, false);
      expect(viewModel.errorMessage, isNull);
    });

    test('Tab switching and visibility toggles', () {
      viewModel.setTab(AuthTab.register);
      expect(viewModel.currentTab, AuthTab.register);

      viewModel.togglePasswordVisibility();
      expect(viewModel.obscurePassword, false);

      viewModel.toggleConfirmPasswordVisibility();
      expect(viewModel.obscureConfirmPassword, false);
    });

    test('Login validation rejects empty email or invalid email', () async {
      final emptyResult = await viewModel.login(email: '', password: 'password123');
      expect(emptyResult, false);
      expect(viewModel.errorMessage, contains('email wajib diisi'));

      final invalidResult = await viewModel.login(email: 'bukan-email', password: 'password123');
      expect(invalidResult, false);
      expect(viewModel.errorMessage, contains('tidak valid'));
    });

    test('Register validation checks name, email, password length & match', () async {
      // Empty name
      var res = await viewModel.register(
        nama: '',
        email: 'test@isyarat.id',
        password: 'password123',
        confirmPassword: 'password123',
      );
      expect(res, false);
      expect(viewModel.errorMessage, contains('Nama lengkap wajib diisi'));

      // Short password (< 8)
      res = await viewModel.register(
        nama: 'Surya',
        email: 'test@isyarat.id',
        password: '123',
        confirmPassword: '123',
      );
      expect(res, false);
      expect(viewModel.errorMessage, contains('minimal 8 karakter'));

      // Password without number
      res = await viewModel.register(
        nama: 'Surya',
        email: 'test@isyarat.id',
        password: 'abcdefgh',
        confirmPassword: 'abcdefgh',
      );
      expect(res, false);
      expect(viewModel.errorMessage, contains('huruf dan angka'));

      // Password mismatch
      res = await viewModel.register(
        nama: 'Surya',
        email: 'test@isyarat.id',
        password: 'password123',
        confirmPassword: 'password456',
      );
      expect(res, false);
      expect(viewModel.errorMessage, contains('tidak cocok'));
    });
  });

  group('OnboardingView & AuthView Widget Rendering', () {
    late LocalStorageService storage;
    late AuthRepository authRepo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorageService(prefs);
      authRepo = AuthRepository(
        storage: storage,
        apiClient: ApiClient(),
      );
    });

    testWidgets('OnboardingView renders brand, slide content, and Lewati button', (tester) async {
      final onboardingVm = OnboardingViewModel(authRepository: authRepo);

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<OnboardingViewModel>.value(
            value: onboardingVm,
            child: OnboardingView(onFinish: () {}),
          ),
        ),
      );

      expect(find.text('Isyarat'), findsOneWidget);
      expect(find.text('Lewati'), findsOneWidget);
      expect(find.text('Belajar Bahasa Isyarat Lebih Mudah & Mandiri'), findsOneWidget);
      expect(find.text('100% Offline & Menjaga Privasi Kamera Anda'), findsOneWidget);
      expect(find.text('Lanjut'), findsOneWidget);
    });

    testWidgets('AuthView renders Login and Register tabs without Guest Mode', (tester) async {
      final authVm = AuthViewModel(authRepository: authRepo);

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<AuthViewModel>.value(
            value: authVm,
            child: AuthView(onAuthSuccess: () {}),
          ),
        ),
      );

      // Verify Header and Hero
      expect(find.text('Isyarat'), findsOneWidget);
      expect(find.text('BISINDO'), findsOneWidget);
      expect(find.text('Selamat Datang'), findsOneWidget);

      // Verify Tabs
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Daftar Baru'), findsOneWidget);

      // Verify No Guest Mode exists
      expect(find.text('Lanjut sebagai Tamu'), findsNothing);

      // Verify Fields
      expect(find.text('Alamat Email'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
      expect(find.text('Masuk Sekarang'), findsOneWidget);
    });
  });
}
