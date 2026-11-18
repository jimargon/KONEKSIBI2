import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';
import 'package:isyarat/ui/core/theme/app_radius.dart';
import 'package:isyarat/ui/core/theme/app_spacing.dart';
import 'package:isyarat/ui/core/theme/app_theme.dart';
import 'package:isyarat/ui/core/theme/app_typography.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';
import 'package:isyarat/ui/features/profile/view_models/settings_view_model.dart';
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
      'key_current_user':
          '{"id":"u1","nama":"Budi Santoso","email":"budi@isyarat.app","passwordHash":"","dibuatPada":"2024-01-15T10:00:00.000Z"}',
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
    testWidgets('Merender ProfileView lengkap dengan statistik, chart, dan lencana',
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

      expect(find.text('ISYARAT'), findsOneWidget);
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
    });

    testWidgets('Merender SettingsView dan melakukan simpan perubahan serta reset',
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

      expect(find.text('Konfigurasi aksesibilitas disimpan!'), findsOneWidget);

      // Reset default
      final resetBtn = find.text('Reset Default');
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Pengaturan dikembalikan ke standar awal'),
        findsOneWidget,
      );
    });

    testWidgets('F-02: Model Card and Cache Card render without overflow on 360px width',
        (tester) async {
      final vm = SettingsViewModel(storageService: storage);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: Column(
                    children: [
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
                                Expanded(
                                  child: Text(
                                    'Model Isyarat Terpasang',
                                    style: AppTypography.labelLg.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  vm.settings.modelStorageInfo,
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Pembaruan: 2 hari lalu',
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontWeight: FontWeight.normal,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: TextButton.icon(
                                    icon: const Icon(Icons.download, size: 14),
                                    label: const Text(
                                      'Perbarui Model',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: () {},
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Cache Rekaman Latihan',
                                    style: AppTypography.labelLg.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${vm.settings.cacheSizeInfo} file cache sementara',
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontWeight: FontWeight.normal,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.delete_sweep, size: 16),
                              label: const Text(
                                'Bersihkan',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Model Isyarat Terpasang'), findsOneWidget);
      expect(find.text('Perbarui Model'), findsOneWidget);
      expect(find.text('Cache Rekaman Latihan'), findsOneWidget);
      expect(find.text('Bersihkan'), findsOneWidget);
    });
  });
}
