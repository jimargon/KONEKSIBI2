import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/database_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/ui/core/theme/app_theme.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';
import 'package:isyarat/ui/features/profile/view_models/settings_view_model.dart';
import 'package:isyarat/ui/features/profile/views/badges_view.dart';
import 'package:isyarat/ui/features/profile/views/profile_view.dart';
import 'package:isyarat/ui/features/profile/views/settings_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;
  late ApiClient apiClient;
  late AuthRepository authRepository;
  late LessonRepository lessonRepository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_current_user': '{"id":"u1","nama":"Budi Santoso","email":"budi@isyarat.app","passwordHash":"","dibuatPada":"2024-01-15T10:00:00.000Z"}',
      'key_completed_lessons': ['l1', 'l2'],
      'key_dominant_hand': 'kanan',
      'key_daily_reminder': true,
    });
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
    apiClient = ApiClient();
    authRepository = AuthRepository(storage: storage, apiClient: apiClient);
    lessonRepository = LessonRepository(storage: storage, apiClient: apiClient);
  });

  group('ProfileViewModel Tests', () {
    test('State awal profil dan statistik terinisialisasi dengan benar', () {
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
      );

      expect(vm.displayName, 'Budi Santoso');
      expect(vm.handleText, '@budi.id');
      expect(vm.stats.level, 15); // 14 + (2 ~/ 2)
      expect(vm.stats.totalXp, 4850 + (2 * 120));
      expect(vm.stats.streakDays, 18);
      expect(vm.stats.masteredSignsCount, 142 + (2 * 4));
      expect(vm.stats.cameraAccuracy, 91.4);
      expect(vm.stats.badges.length, 4);
      expect(vm.stats.joinDateText, 'Bergabung Sejak Januari 2024');
    });

    test('setDominantHand memperbarui state dan storage', () async {
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
      );

      await vm.setDominantHand('kiri');
      expect(vm.settings.dominantHand, 'kiri');
      expect(storage.getDominantHand(), 'kiri');
    });

    test('toggleDailyReminder memperbarui state dan storage', () async {
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
      );

      await vm.toggleDailyReminder(false);
      expect(vm.settings.dailyReminderEnabled, false);
      expect(storage.getDailyReminder(), false);
    });

    test('signOut memicu logout akun', () async {
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
      );

      expect(authRepository.isLoggedIn, true);
      await vm.signOut();
      expect(authRepository.isLoggedIn, false);
    });

    test('Target harian, waktu belajar, dan streak terhubung dan dapat diperbarui', () async {
      final userRepo = UserRepository(databaseService: DatabaseService());
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
        userRepository: userRepo,
      );

      // Pastikan target harian dan streak terinisialisasi
      expect(vm.stats.streakDays, 18);
      expect(vm.stats.streakRecord, contains('24'));
      expect(vm.stats.dailyTarget, 'Target: 20 mnt/hari');

      // Catat waktu belajar 20 menit (1200 detik)
      await vm.recordStudySession(1200, xpEarned: 50, targetMinutes: 20);

      expect(vm.stats.dailyTargetMet, true);
      expect(vm.stats.weeklyStudyDuration, isNotEmpty);
    });

    test('XP bertambah, level naik secara deterministik, dan tier serta gelar kehormatan terbarui', () async {
      final userRepo = UserRepository(databaseService: DatabaseService());
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
        userRepository: userRepo,
      );

      // Baseline awal (4850 + 2 * 120 = 5090 XP, Level 15)
      expect(vm.stats.totalXp, 5090);
      expect(vm.stats.level, 15);
      expect(vm.stats.tier, 'Tier III');
      expect(vm.stats.honorTitle, 'Pejuang Isyarat Tangguh');

      // Tambah 1000 XP (5090 + 1000 = 6090 XP -> Level 18 -> Tier IV)
      await vm.addXp(1000);

      expect(vm.stats.totalXp, 6090);
      expect(vm.stats.level, 18);
      expect(vm.stats.tier, 'Tier IV');
      expect(vm.stats.honorTitle, 'Ahli Isyarat Terampil');

      // Tambah lagi 1500 XP (6090 + 1500 = 7590 XP -> Level 22 -> Tier V)
      await vm.addXp(1500);

      expect(vm.stats.totalXp, 7590);
      expect(vm.stats.level, 22);
      expect(vm.stats.tier, 'Tier V');
      expect(vm.stats.honorTitle, 'Mahaguru Isyarat Nusantara');
    });

    test('Statistik akurasi kamera, presisi gestur, taraf mahir, dan diagram batang terintegrasi database', () async {
      final userRepo = UserRepository(databaseService: DatabaseService());
      final vm = ProfileViewModel(
        authRepository: authRepository,
        storageService: storage,
        userRepository: userRepo,
      );

      // Verifikasi statistik awal
      expect(vm.stats.cameraAccuracy, 91.4);
      expect(vm.stats.movementAccuracyPercentage, 91);
      expect(vm.stats.masteryTierLabel, 'Taraf Mahir Muda');
      expect(vm.stats.weeklyActivity.length, 7);

      // Catat riwayat latihan gestur kamera baru dengan akurasi 98%
      await userRepo.recordPracticeHistory(
        userId: 'u1',
        tipe: 'camera_gesture',
        signId: 'sign_a',
        akurasi: 0.98,
        statusSukses: true,
      );

      await vm.refreshStats();

      expect(vm.stats.cameraAccuracy, isNotNull);
      expect(vm.stats.movementAccuracyPercentage, greaterThanOrEqualTo(90));
      expect(vm.stats.masteryTierLabel, isNotEmpty);
    });
  });

  group('SettingsViewModel Tests', () {
    test('State awal pengaturan termuat dari storage', () {
      final vm = SettingsViewModel(storageService: storage);

      expect(vm.settings.dominantHand, 'kanan');
      expect(vm.settings.cameraFps, 60);
      expect(vm.settings.showSkeletonOverlay, true);
      expect(vm.settings.dialect, 'bisindo_standar');
      expect(vm.settings.videoAngle, 'mirror');
      expect(vm.settings.playbackSpeed, 1.0);
      expect(vm.settings.hapticFeedback, true);
      expect(vm.settings.ttsAudioPrompt, true);
      expect(vm.settings.closedCaptions, true);
      expect(vm.isCacheCleared, false);
    });

    test('Modifikasi pengaturan dan simpan ke storage', () async {
      final vm = SettingsViewModel(storageService: storage);

      vm.setDominantHand('kedua');
      vm.setCameraFps(30);
      vm.setShowSkeleton(false);
      vm.setDialect('bisindo_percakapan');
      vm.setVideoAngle('front');
      vm.setPlaybackSpeed(0.75);
      vm.setHapticFeedback(false);
      vm.setTtsAudioPrompt(false);
      vm.setHighContrast(true);
      vm.setClosedCaptions(false);
      vm.setTextSize('ekstra');

      await vm.saveSettings();

      expect(storage.getDominantHand(), 'kedua');
      expect(storage.getCameraFps(), 30);
      expect(storage.getShowSkeleton(), false);
      expect(storage.getDialect(), 'bisindo_percakapan');
      expect(storage.getVideoAngle(), 'front');
      expect(storage.getPlaybackSpeed(), 0.75);
      expect(storage.getHapticFeedback(), false);
      expect(storage.getTtsAudioPrompt(), false);
      expect(storage.getHighContrast(), true);
      expect(storage.getClosedCaptions(), false);
      expect(storage.getTextSize(), 'ekstra');
    });

    test('restoreDefaults memulihkan ke pengaturan standar', () async {
      final vm = SettingsViewModel(storageService: storage);

      vm.setCameraFps(30);
      await vm.saveSettings();
      expect(storage.getCameraFps(), 30);

      await vm.restoreDefaults();
      expect(vm.settings.cameraFps, 60);
      expect(storage.getCameraFps(), 60);
    });

    test('clearCache mengosongkan cache rekaman', () async {
      final vm = SettingsViewModel(storageService: storage);

      await vm.clearCache();
      expect(vm.isCacheCleared, true);
      expect(vm.settings.cacheSizeInfo, '0 MB');
    });
  });

  group('ProfileView & SettingsView Widget Tests', () {
    testWidgets(
      'Merender ProfileView lengkap dengan statistik, chart, dan lencana',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<LocalStorageService>.value(value: storage),
              Provider<ApiClient>.value(value: apiClient),
              Provider<AuthRepository>.value(value: authRepository),
              Provider<LessonRepository>.value(value: lessonRepository),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const ProfileView(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('KONEKSIBI'), findsOneWidget);
        expect(find.text('Profil & Statistik'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('GELAR KEHORMATAN'), findsOneWidget);
        expect(find.text('Pejuang Isyarat Tangguh'), findsOneWidget);
        expect(find.text('Total Pengalaman'), findsOneWidget);
        expect(find.text('Streak Belajar'), findsOneWidget);
        expect(find.text('Waktu Belajar'), findsOneWidget);
        expect(find.text('Penguasaan Isyarat'), findsOneWidget);
        expect(find.text('Lencana & Prestasi'), findsOneWidget);
        expect(find.text('Pengaturan & Aksesibilitas'), findsOneWidget);
        expect(find.text('Keluar dari Akun'), findsOneWidget);

        // Dialog logout
        final logoutBtn = find.text('Keluar dari Akun');
        await tester.ensureVisible(logoutBtn);
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();

        expect(find.text('Keluar dari Akun?'), findsOneWidget);
        expect(find.text('Batal'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(find.text('Keluar dari Akun?'), findsNothing);
      },
    );

    testWidgets(
      'Merender SettingsView dan melakukan simpan perubahan serta reset',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<LocalStorageService>.value(value: storage),
              Provider<ApiClient>.value(value: apiClient),
              Provider<AuthRepository>.value(value: authRepository),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsView(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pengaturan & Aksesibilitas'), findsOneWidget);
        expect(find.text('Deteksi AI & Kamera'), findsOneWidget);
        expect(find.text('Dialek & Model Isyarat'), findsOneWidget);
        expect(find.text('Umpan Balik Inklusif'), findsOneWidget);
        expect(find.text('Data Offline & Privasi'), findsOneWidget);
        expect(find.text('Simpan Perubahan'), findsOneWidget);

        // Simpan perubahan
        final saveBtn = find.text('Simpan Perubahan');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Konfigurasi aksesibilitas disimpan!'),
          findsOneWidget,
        );

        // Reset default
        final resetBtn = find.text('Reset Default');
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Pengaturan dikembalikan ke standar awal'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'F-07: SettingsView renders full content without overflow on 360x640',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<LocalStorageService>.value(value: storage),
              Provider<ApiClient>.value(value: apiClient),
              Provider<AuthRepository>.value(value: authRepository),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsView(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final saveBtn = find.text('Simpan Perubahan');
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('30 FPS'), findsOneWidget);
        expect(find.text('60 FPS'), findsOneWidget);
        expect(find.text('Depan'), findsOneWidget);
        expect(find.text('Cermin'), findsOneWidget);
        expect(find.text('3D Rotasi'), findsOneWidget);
        expect(find.text('0.5x'), findsOneWidget);
        expect(find.text('1.0x'), findsOneWidget);
      },
    );

    test(
      'F-10: Streak is synchronized and storage labels are explicit',
      () async {
        await storage.setDailyStreak(7);
        final profileVm = ProfileViewModel(
          authRepository: authRepository,
          storageService: storage,
        );
        expect(profileVm.stats.streakDays, 7);
        expect(profileVm.stats.streakBannerMotivation.contains('7 hari'), true);

        final settingsVm = SettingsViewModel(storageService: storage);
        expect(settingsVm.settings.modelStorageInfo, contains('142 MB'));
        expect(settingsVm.settings.cacheSizeInfo, contains('128 MB'));
      },
    );

    testWidgets(
      'F-14: Technical terms have clear explanatory subtitles in SettingsView',
      (tester) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<LocalStorageService>.value(value: storage),
              Provider<ApiClient>.value(value: apiClient),
              Provider<AuthRepository>.value(value: authRepository),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsView(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // F-14: Explanations for technical terms
        expect(find.textContaining('Ambang batas kecocokan'), findsOneWidget);
        expect(
          find.textContaining('Kecepatan bingkai per detik'),
          findsOneWidget,
        );
        expect(find.textContaining('sendi tangan MediaPipe'), findsOneWidget);
        expect(
          find.textContaining('Getaran Haptik Konfirmasi'),
          findsOneWidget,
        );
        expect(find.textContaining('Text-to-Speech'), findsOneWidget);
        expect(find.textContaining('Closed Captions'), findsOneWidget);
      },
    );

    test(
      'ProfileViewModel & UserRepository: Mengambil katalog 16 lencana, mengubah toggle visibilitas, dan unlock lencana baru',
      () async {
        final db = DatabaseService();
        final userRepo = UserRepository(databaseService: db);
        final vm = ProfileViewModel(
          authRepository: authRepository,
          storageService: storage,
          userRepository: userRepo,
        );

        // Tunggu inisialisasi awal
        await vm.refreshStats();

        // 1. Verifikasi katalog lengkap 16 lencana
        expect(vm.stats.allBadges.length, 16);
        // Default displayed: b1, b2, b3, b4 (4 lencana aktif di profil)
        expect(vm.stats.badges.length, 4);
        expect(vm.stats.unlockedBadgesCount, 5); // b1 s/d b5 terbuka

        // 2. Toggle visibilitas: sembunyikan b1 dari profil
        await vm.toggleBadgeVisibility('b1', false);
        expect(vm.stats.badges.length, 3);
        final b1 = vm.stats.allBadges.firstWhere((b) => b.id == 'b1');
        expect(b1.isDisplayed, false);

        // Kembalikan b1 agar aktif kembali
        await vm.toggleBadgeVisibility('b1', true);
        expect(vm.stats.badges.length, 4);

        // 3. Unlock lencana baru: b6 (Kolektor Kata)
        await vm.unlockBadge('b6');
        final b6 = vm.stats.allBadges.firstWhere((b) => b.id == 'b6');
        expect(b6.isUnlocked, true);
        expect(b6.isDisplayed, true);
        expect(vm.stats.badges.length, 5);
        expect(vm.stats.unlockedBadgesCount, 6);
      },
    );

    testWidgets(
      'BadgesView: Merender halaman koleksi lencana lengkap dengan filter tab dan fitur toggle',
      (tester) async {
        final db = DatabaseService();
        final userRepo = UserRepository(databaseService: db);
        final vm = ProfileViewModel(
          authRepository: authRepository,
          storageService: storage,
          userRepository: userRepo,
        );
        await vm.refreshStats();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: BadgesView(viewModel: vm),
          ),
        );
        await tester.pumpAndSettle();

        // Header & statistik koleksi
        expect(find.text('Lencana Prestasi'), findsOneWidget);
        expect(find.text('Koleksi Lencana'), findsOneWidget);
        expect(find.textContaining('16 Terbuka'), findsOneWidget);

        // Tab filter
        expect(find.textContaining('Semua (16)'), findsOneWidget);
        expect(find.textContaining('Didapat (5)'), findsOneWidget);
        expect(find.textContaining('Terkunci (11)'), findsOneWidget);

        // Kartu lencana awal
        expect(find.text('Tangan Cepat'), findsOneWidget);
        expect(find.text('Kamera Master'), findsOneWidget);

        // Klik tab 'Didapat'
        await tester.tap(find.textContaining('Didapat (5)'));
        await tester.pumpAndSettle();
        expect(find.text('Tangan Cepat'), findsOneWidget);

        // Klik tab 'Terkunci'
        await tester.tap(find.textContaining('Terkunci (11)'));
        await tester.pumpAndSettle();
        expect(find.text('Kolektor Kata'), findsOneWidget);
        expect(find.text('Terkunci'), findsWidgets);

        // Kembali ke tab 'Semua'
        await tester.tap(find.textContaining('Semua (16)'));
        await tester.pumpAndSettle();

        // Buka dialog detail dengan mengetuk kartu lencana
        await tester.tap(find.text('Tangan Cepat'));
        await tester.pumpAndSettle();
        expect(find.text('Tingkat Emas'), findsOneWidget);
        expect(find.text('Tutup'), findsOneWidget);

        // Tutup dialog
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();
        expect(find.text('Tingkat Emas'), findsNothing);
      },
    );

    testWidgets(
      'ProfileView: Tapping "Lihat Semua" lencana membuka halaman BadgesView',
      (tester) async {
        final db = DatabaseService();
        final userRepo = UserRepository(databaseService: db);
        final vm = ProfileViewModel(
          authRepository: authRepository,
          storageService: storage,
          userRepository: userRepo,
        );
        await vm.refreshStats();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<LocalStorageService>.value(value: storage),
              Provider<ApiClient>.value(value: apiClient),
              Provider<AuthRepository>.value(value: authRepository),
              Provider<UserRepository>.value(value: userRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: ProfileView(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Cari tombol 'Lihat Semua'
        final seeAllFinder = find.byKey(const Key('btn_badges_see_all'));
        expect(seeAllFinder, findsOneWidget);

        await tester.ensureVisible(seeAllFinder);
        await tester.tap(seeAllFinder);
        await tester.pumpAndSettle();

        // Memastikan BadgesView terbuka
        expect(find.byType(BadgesView), findsOneWidget);
        expect(find.text('Lencana Prestasi'), findsOneWidget);
        expect(find.textContaining('Semua (16)'), findsOneWidget);
      },
    );
  });
}
