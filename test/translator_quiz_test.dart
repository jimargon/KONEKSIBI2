import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/ui/core/theme/app_theme.dart';
import 'package:isyarat/ui/core/widgets/camera_feed/camera_feed_view.dart';
import 'package:isyarat/ui/features/quiz/view_models/quiz_view_model.dart';
import 'package:isyarat/ui/features/quiz/views/quiz_view.dart';
import 'package:isyarat/ui/features/translator/view_models/translator_view_model.dart';
import 'package:isyarat/ui/features/translator/views/translator_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;
  late ApiClient apiClient;
  late LessonRepository lessonRepository;
  late AuthRepository authRepository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_current_user':
          '{"id":"u1","nama":"Surya","email":"surya@test.com","passwordHash":"","dibuatPada":"2026-11-02T10:00:00.000Z"}',
    });
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
    apiClient = ApiClient();
    authRepository = AuthRepository(storage: storage, apiClient: apiClient);
    lessonRepository = LessonRepository(storage: storage, apiClient: apiClient);
  });

  group('TranslatorViewModel Tests', () {
    test('State awal inisialisasi dengan benar', () {
      final vm = TranslatorViewModel();
      expect(vm.currentWord, 'TERIMA KASIH');
      expect(vm.currentConfidence, 0.94);
      expect(vm.isFrozen, false);
      expect(vm.isSentenceMode, false);
      expect(vm.history.isNotEmpty, true);
      vm.dispose();
    });

    test('togglePause mengubah status isFrozen', () {
      final vm = TranslatorViewModel();
      expect(vm.isFrozen, false);
      vm.togglePause();
      expect(vm.isFrozen, true);
      vm.togglePause();
      expect(vm.isFrozen, false);
      vm.dispose();
    });

    test('setSentenceMode mengubah mode kata vs kalimat', () {
      final vm = TranslatorViewModel();
      expect(vm.isSentenceMode, false);
      vm.setSentenceMode(true);
      expect(vm.isSentenceMode, true);
      vm.setSentenceMode(false);
      expect(vm.isSentenceMode, false);
      vm.dispose();
    });

    test('clearBuffer mereset kata dan keyakinan deteksi', () {
      final vm = TranslatorViewModel();
      vm.clearBuffer();
      expect(vm.currentWord, '...');
      expect(vm.currentConfidence, 0.0);
      vm.dispose();
    });

    test('addCurrentToHistory dan clearHistory bekerja', () {
      final vm = TranslatorViewModel();
      final initialCount = vm.history.length;
      vm.addCurrentToHistory();
      expect(vm.history.length, initialCount + 1);

      vm.clearHistory();
      expect(vm.history.isEmpty, true);
      vm.dispose();
    });
  });

  group('QuizViewModel Tests', () {
    test('State awal kuis terisi dengan 5 pertanyaan', () {
      final vm = QuizViewModel();
      expect(vm.questions.length, 5);
      expect(vm.currentIndex, 0);
      expect(vm.lives, 3);
      expect(vm.earnedXp, 0);
      expect(vm.selectedOptionIndex, isNull);
      expect(vm.isAnswerChecked, false);
    });

    test('selectOption memilih opsi jawaban', () {
      final vm = QuizViewModel();
      vm.selectOption(1);
      expect(vm.selectedOptionIndex, 1);
    });

    test('checkAnswer jawaban benar menambah XP dan hitungan benar', () {
      final vm = QuizViewModel();
      // Pertanyaan 1: Correct index = 2 (Terima Kasih)
      vm.selectOption(2);
      vm.checkAnswer();

      expect(vm.isAnswerChecked, true);
      expect(vm.isCurrentCorrect, true);
      expect(vm.earnedXp, 20);
      expect(vm.correctCount, 1);
      expect(vm.wrongCount, 0);
      expect(vm.lives, 3);
    });

    test('checkAnswer jawaban salah mengurangi nyawa (lives)', () {
      final vm = QuizViewModel();
      // Pertanyaan 1: Salah index = 0
      vm.selectOption(0);
      vm.checkAnswer();

      expect(vm.isAnswerChecked, true);
      expect(vm.isCurrentCorrect, false);
      expect(vm.earnedXp, 0);
      expect(vm.correctCount, 0);
      expect(vm.wrongCount, 1);
      expect(vm.lives, 2);
    });

    test('F-08: Standardized XP and lives constants and deterministic calculation', () {
      final vm = QuizViewModel();
      expect(QuizViewModel.initialLives, 3);
      expect(QuizViewModel.xpPerCorrect, 20);
      expect(vm.lives, QuizViewModel.initialLives);
      expect(vm.earnedXp, 0);

      // Question 1: correct answer
      vm.selectOption(vm.currentQuestion.correctOptionIndex);
      vm.checkAnswer();
      expect(vm.earnedXp, 20);

      // Question 2: correct answer
      vm.nextQuestion();
      vm.selectOption(vm.currentQuestion.correctOptionIndex);
      vm.checkAnswer();
      expect(vm.earnedXp, 40);

      // Question 3: wrong answer
      vm.nextQuestion();
      final wrongOption = (vm.currentQuestion.correctOptionIndex + 1) % vm.currentQuestion.options.length;
      vm.selectOption(wrongOption);
      vm.checkAnswer();
      expect(vm.earnedXp, 40);
      expect(vm.lives, 2);
    });

    test('nextQuestion maju ke pertanyaan berikutnya', () {
      final vm = QuizViewModel();
      vm.selectOption(2);
      vm.checkAnswer();
      vm.nextQuestion();

      expect(vm.currentIndex, 1);
      expect(vm.selectedOptionIndex, isNull);
      expect(vm.isAnswerChecked, false);
    });

    test('restartQuiz mengembalikan seluruh status awal', () {
      final vm = QuizViewModel();
      vm.selectOption(0);
      vm.checkAnswer();
      expect(vm.lives, 2);

      vm.restartQuiz();
      expect(vm.currentIndex, 0);
      expect(vm.lives, 3);
      expect(vm.earnedXp, 0);
      expect(vm.correctCount, 0);
      expect(vm.selectedOptionIndex, isNull);
    });
  });

  group('TranslatorView Widget Tests', () {
    testWidgets('Merender TranslatorView lengkap dengan viewfinder dan HUD',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TranslatorView(),
        ),
      );
      await tester.pump();

      expect(find.text('ISYARAT'), findsOneWidget);
      expect(find.text('Penerjemah'), findsOneWidget);
      expect(find.text('Mode Offline Aktif'), findsOneWidget);
      expect(find.text('Hasil Terjemahan Langsung'), findsOneWidget);
      expect(find.text('TERIMA KASIH'), findsOneWidget);
      expect(find.text('Bicara (TTS)'), findsOneWidget);
      expect(find.text('Salin Teks'), findsOneWidget);
    });

    testWidgets('F-09: Tapping mode pill displays clear explanation and flash icon has informative tooltip',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TranslatorView(),
        ),
      );
      await tester.pump();

      expect(find.byTooltip('Lampu Kilat: Nonaktif'), findsOneWidget);

      final modePill = find.text('Mode Offline Aktif');
      await tester.tap(modePill);
      await tester.pump();

      expect(
        find.text('Mode Online Aktif: Pemrosesan deteksi didukung server cloud'),
        findsOneWidget,
      );
    });

    testWidgets('Membuka bottom sheet panduan posisi kamera', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TranslatorView(),
        ),
      );
      await tester.pump();

      final helpBtn = find.byIcon(Icons.help_outline);
      expect(helpBtn, findsOneWidget);
      await tester.tap(helpBtn);
      await tester.pumpAndSettle();

      expect(find.text('Panduan Posisi Kamera'), findsOneWidget);
      expect(find.text('Cahaya Cukup'), findsOneWidget);
      expect(find.text('Jarak 0.5 - 1 Meter'), findsOneWidget);

      await tester.tap(find.text('Mengerti, Kembali ke Kamera'));
      await tester.pumpAndSettle();
      expect(find.text('Panduan Posisi Kamera'), findsNothing);
    });
  });

  group('QuizView Widget Tests', () {
    testWidgets('Merender QuizView dan memungkinkan memilih & memeriksa jawaban',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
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
            home: const QuizView(
              chapterTitle: 'Bab 4: Sehari-hari',
              lessonId: 'lesson_4',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kuis Pemahaman'), findsOneWidget);
      expect(find.text('Bab 4: Sehari-hari'), findsOneWidget);
      expect(find.text('Pertanyaan 1 dari 5'), findsOneWidget);
      expect(find.text('Periksa Jawaban'), findsOneWidget);

      // Scroll dan pilih opsi C ('Terima Kasih')
      final optionFinder = find.text('Terima Kasih');
      await tester.ensureVisible(optionFinder);
      await tester.tap(optionFinder);
      await tester.pumpAndSettle();

      // Klik 'Periksa Jawaban'
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();

      // Feedback banner muncul
      expect(find.text('Luar Biasa, Jawaban Tepat! 🎉'), findsOneWidget);
      expect(find.text('Lanjut Pertanyaan Berikutnya'), findsOneWidget);

      // Lanjut ke pertanyaan berikutnya
      await tester.tap(find.text('Lanjut Pertanyaan Berikutnya'));
      await tester.pumpAndSettle();

      expect(find.text('Pertanyaan 2 dari 5'), findsOneWidget);
    });

    testWidgets('F-03: QuizView hides answer text on sign placeholder before checking answer',
        (tester) async {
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
            home: const QuizView(
              chapterTitle: 'Bab 4: Sehari-hari',
              lessonId: 'lesson_4',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure question sign word is hidden before checking
      expect(find.text('Tebak Isyarat Ini'), findsOneWidget);
      expect(find.text('TERIMA KASIH'), findsNothing);

      // Select an option and check answer
      final optionFinder = find.text('Terima Kasih');
      await tester.ensureVisible(optionFinder);
      await tester.tap(optionFinder);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();

      // Now answer is shown in placeholder
      expect(find.text('TERIMA KASIH'), findsOneWidget);
      expect(find.text('Tebak Isyarat Ini'), findsNothing);
    });
  });

  group('LiveCameraFeed Universal Component Tests', () {
    testWidgets('Merender LiveCameraFeed secara aman di lingkungan non-web/stub',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 400,
              child: LiveCameraFeed(
                isFrontCamera: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LiveCameraFeed), findsOneWidget);
      expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
    });

    testWidgets('Merender overlay dan menangani simulasi saat error kamera',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 400,
              child: LiveCameraFeed(
                isFrontCamera: true,
                overlay: const Center(
                  child: Text('Landmarks Overlay Active'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Landmarks Overlay Active'), findsOneWidget);
    });
  });
}
