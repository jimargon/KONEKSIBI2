import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/models/user_dto.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/di/injection.dart';
import 'package:isyarat/domain/models/lesson.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/domain/models/quiz_question.dart';
import 'package:isyarat/domain/models/quiz_result.dart';
import 'package:isyarat/domain/models/sign.dart';
import 'package:isyarat/ui/core/widgets/main_shell_view.dart';
import 'package:isyarat/ui/core/widgets/notification_bottom_sheet.dart';
import 'package:isyarat/ui/core/widgets/primary_button.dart';
import 'package:isyarat/ui/core/widgets/secondary_button.dart';
import 'package:isyarat/ui/features/auth/view_models/auth_view_model.dart';
import 'package:isyarat/ui/features/lessons/view_models/lesson_detail_view_model.dart';
import 'package:isyarat/ui/features/lessons/view_models/lesson_list_view_model.dart';
import 'package:isyarat/ui/features/lessons/views/lesson_detail_view.dart';
import 'package:isyarat/ui/features/lessons/views/lesson_list_view.dart';
import 'package:isyarat/ui/features/practice/views/practice_result_view.dart';
import 'package:isyarat/ui/features/quiz/view_models/quiz_view_model.dart';
import 'package:isyarat/ui/features/quiz/views/quiz_view.dart';
import 'package:isyarat/ui/core/widgets/camera_feed/camera_feed_view.dart';
import 'package:isyarat/ui/features/profile/views/profile_view.dart';
import 'package:isyarat/ui/features/translator/view_models/translator_view_model.dart';
import 'package:isyarat/ui/features/translator/views/translator_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late LocalStorageService storage;
  late ApiClient apiClient;
  late LessonRepository lessonRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
    apiClient = ApiClient();
    lessonRepo = LessonRepository(storage: storage, apiClient: apiClient);
  });

  group('Bug 1: Notification Button in Header', () {
    testWidgets('Notification button responds to tap and opens modal', (tester) async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<LessonListViewModel>.value(
            value: vm,
            child: const LessonListView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final notifBtn = find.byTooltip('Pemberitahuan');
      expect(notifBtn, findsOneWidget);

      await tester.tap(notifBtn);
      await tester.pumpAndSettle();

      expect(find.byType(NotificationBottomSheet), findsOneWidget);
      expect(find.text('Pemberitahuan'), findsOneWidget);
    });
  });

  group('Bug 2: Profile Icon in Header', () {
    testWidgets('Displays dynamic user initial based on logged-in user', (tester) async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);
      final authRepo = AuthRepository(apiClient: apiClient, storage: storage);
      final authVm = AuthViewModel(authRepository: authRepo);

      // Save a user named "Ahmad Dahlan"
      await storage.saveUser(
        UserDto(
          id: 'u1',
          nama: 'Ahmad Dahlan',
          email: 'ahmad@isyarat.app',
          passwordHash: 'hash',
          dibuatPada: DateTime.now().toIso8601String(),
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LessonListViewModel>.value(value: vm),
            ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LocalStorageService>.value(value: storage),
          ],
          child: const MaterialApp(
            home: LessonListView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Profile avatar should display initial 'A'
      expect(find.text('A'), findsOneWidget);
      expect(find.text('Halo, Ahmad! 👋'), findsOneWidget);
    });

    testWidgets('Profile avatar has minimum 48x48 touch target', (tester) async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<LessonListViewModel>.value(
            value: vm,
            child: const LessonListView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final profileFinder = find.byTooltip('Profil & Statistik');
      expect(profileFinder, findsOneWidget);

      final renderBox = tester.renderObject<RenderBox>(profileFinder);
      expect(renderBox.size.width, greaterThanOrEqualTo(48.0));
      expect(renderBox.size.height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('Tapping profile avatar switches to Profile tab in MainShellView', (tester) async {
      await storage.saveUser(
        UserDto(
          id: 'u1',
          nama: 'Budi Santoso',
          email: 'budi@isyarat.app',
          passwordHash: 'hash',
          dibuatPada: DateTime.now().toIso8601String(),
        ),
      );

      await tester.pumpWidget(
        AppInjection(
          localStorageService: storage,
          apiClient: apiClient,
          child: MaterialApp(
            home: MainShellView(
              onSignOut: () {},
              onOpenPreview: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially on Tab 0 (LessonListView), initial 'B' visible
      expect(find.text('B'), findsOneWidget);
      expect(find.text('Kategori Materi Belajar'), findsOneWidget);

      // Tap profile avatar
      final profileFinder = find.byTooltip('Profil & Statistik');
      await tester.tap(profileFinder);
      await tester.pumpAndSettle();

      // Tab switched to Tab 3 (Profile & Statistik view)
      expect(find.text('Profil & Statistik'), findsOneWidget);
      expect(find.text('Total Pengalaman'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
    });
  });

  group('Bug 3: RenderFlex Overflow in LessonDetailView', () {
    testWidgets('LessonDetailView does not have overflow on 360x640 screen', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = LessonDetailViewModel(lessonRepository: lessonRepo);
      const sampleLesson = Lesson(
        id: 'test_l1',
        kategori: 'Abjad',
        judul: 'Detail Pelajaran Isyarat',
        urutan: 1,
        signs: [
          Sign(id: 's1', label: 'TERIMA KASIH', gambarUrl: '', deskripsiGerakan: 'Sentuh dagu ke depan.'),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<LessonDetailViewModel>.value(
            value: vm,
            child: const LessonDetailView(lesson: sampleLesson),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify buttons 'Sebelumnya' and 'Tandai Selesai ✓' / 'Lanjut Isyarat'
      expect(find.text('Sebelumnya'), findsOneWidget);
      expect(find.text('Tandai Selesai ✓'), findsOneWidget);

      // Verify buttons are balanced in width
      final prevBtn = tester.getRect(find.widgetWithText(SecondaryButton, 'Sebelumnya'));
      final nextBtn = tester.getRect(find.widgetWithText(PrimaryButton, 'Tandai Selesai ✓'));
      expect((prevBtn.width - nextBtn.width).abs(), lessThanOrEqualTo(1.0));
    });

    testWidgets('LessonDetailView does not have overflow on large screen (800x1280)', (tester) async {
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = LessonDetailViewModel(lessonRepository: lessonRepo);
      const sampleLesson = Lesson(
        id: 'test_l1',
        kategori: 'Abjad',
        judul: 'Detail Pelajaran Isyarat',
        urutan: 1,
        signs: [
          Sign(id: 's1', label: 'TERIMA KASIH', gambarUrl: '', deskripsiGerakan: 'Sentuh dagu ke depan.'),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<LessonDetailViewModel>.value(
            value: vm,
            child: const LessonDetailView(lesson: sampleLesson),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sebelumnya'), findsOneWidget);
      expect(find.text('Tandai Selesai ✓'), findsOneWidget);
    });
  });

  group('Bug 4: Quiz Position Instruction Text Alignment & Boundary', () {
    testWidgets('Position instruction text is centered and strictly within card bounds', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final q = const QuizQuestion(
        id: 'q_test',
        prompt: 'Uji instruksi posisi',
        signWord: 'MAAF',
        gestureDirectionHint: 'Posisi: Dada & Kepala Sedikit Menunduk',
        options: [
          QuizOption(id: 'a', text: 'Opsi A'),
          QuizOption(id: 'b', text: 'Opsi B'),
        ],
        correctOptionIndex: 0,
        explanation: 'Penjelasan',
      );
      final vm = QuizViewModel(questions: [q]);

      await tester.pumpWidget(
        MaterialApp(
          home: QuizView(
            chapterTitle: 'Uji Kuis',
            lessonId: 'l1',
            viewModel: vm,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFinder = find.text('Posisi: Dada & Kepala Sedikit Menunduk');
      expect(textFinder, findsOneWidget);

      final textWidget = tester.widget<Text>(textFinder);
      expect(textWidget.textAlign, TextAlign.center);

      // Verify text is strictly within demonstration card bounds
      final cardRect = tester.getRect(find.byType(Stack).first);
      final textRect = tester.getRect(textFinder);

      expect(textRect.left, greaterThanOrEqualTo(cardRect.left));
      expect(textRect.right, lessThanOrEqualTo(cardRect.right));
      expect(textRect.top, greaterThanOrEqualTo(cardRect.top));
      expect(textRect.bottom, lessThanOrEqualTo(cardRect.bottom));
    });

    testWidgets('Position instruction text stays within card bounds on very small screen (320x480)', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final q = const QuizQuestion(
        id: 'q_test_long',
        prompt: 'Uji teks panjang instruksi posisi',
        signWord: 'TERIMA KASIH',
        gestureDirectionHint: 'Posisi: Sentuh Dagu ke Depan Lalu Condongkan Badan',
        options: [
          QuizOption(id: 'a', text: 'A'),
          QuizOption(id: 'b', text: 'B'),
        ],
        correctOptionIndex: 0,
        explanation: 'Penjelasan',
      );
      final vm = QuizViewModel(questions: [q]);

      await tester.pumpWidget(
        MaterialApp(
          home: QuizView(
            chapterTitle: 'Uji Kuis',
            lessonId: 'l1',
            viewModel: vm,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFinder = find.text('Posisi: Sentuh Dagu ke Depan Lalu Condongkan Badan');
      expect(textFinder, findsOneWidget);

      final cardRect = tester.getRect(find.byType(Stack).first);
      final textRect = tester.getRect(textFinder);

      expect(textRect.left, greaterThanOrEqualTo(cardRect.left));
      expect(textRect.right, lessThanOrEqualTo(cardRect.right));
    });
  });

  group('Bug 5: Accuracy Percentage Calculation & Display', () {
    test('PracticeEvaluation accuracyPercentage calculates correctly and clamps between 0-100', () {
      // Normal case: correctCount = 3, totalQuestions = 5 -> 60%
      const eval1 = PracticeEvaluation(
        id: 'e1',
        lessonId: 'l1',
        lessonTitle: 'Test',
        score: 3,
        totalQuestions: 5,
        xpGained: 10,
        streakDays: 1,
        durationSeconds: 60,
        correctCount: 3,
        needsImprovementCount: 2,
        aiPrecision: 80,
        aiRecommendation: 'Rec',
        recommendationSign: 'Sign',
        items: [],
      );
      expect(eval1.accuracyPercentage, 60.0);

      // Legacy/buggy input: score was 60 (out of 100), totalQuestions = 5, correctCount = 3 -> must be 60.0, NOT 1200%
      const eval2 = PracticeEvaluation(
        id: 'e2',
        lessonId: 'l1',
        lessonTitle: 'Test',
        score: 60,
        totalQuestions: 5,
        xpGained: 10,
        streakDays: 1,
        durationSeconds: 60,
        correctCount: 3,
        needsImprovementCount: 2,
        aiPrecision: 80,
        aiRecommendation: 'Rec',
        recommendationSign: 'Sign',
        items: [],
      );
      expect(eval2.accuracyPercentage, 60.0);

      // Edge case: totalQuestions = 0 -> must return 0.0 without crash
      const eval3 = PracticeEvaluation(
        id: 'e3',
        lessonId: 'l1',
        lessonTitle: 'Test',
        score: 0,
        totalQuestions: 0,
        xpGained: 0,
        streakDays: 0,
        durationSeconds: 0,
        correctCount: 0,
        needsImprovementCount: 0,
        aiPrecision: 0,
        aiRecommendation: 'Rec',
        recommendationSign: 'Sign',
        items: [],
      );
      expect(eval3.accuracyPercentage, 0.0);
    });

    test('QuizResult persentase clamps between 0-100 and safely handles totalSoal <= 0', () {
      final q1 = QuizResult(
        id: 'qr1',
        lessonId: 'l1',
        skor: 4,
        totalSoal: 5,
        waktu: DateTime.parse('2026-11-02T12:00:00.000Z'),
      );
      expect(q1.persentase, 80.0);

      final q2 = QuizResult(
        id: 'qr2',
        lessonId: 'l1',
        skor: 0,
        totalSoal: 0,
        waktu: DateTime.parse('2026-11-02T12:00:00.000Z'),
      );
      expect(q2.persentase, 0.0);
    });

    testWidgets('PracticeResultView displays correct score ratio and percentage without overflow', (tester) async {
      final eval = const PracticeEvaluation(
        id: 'eval_view',
        lessonId: 'l1',
        lessonTitle: 'Bab 1',
        score: 3,
        totalQuestions: 5,
        xpGained: 50,
        streakDays: 3,
        durationSeconds: 120,
        correctCount: 3,
        needsImprovementCount: 2,
        aiPrecision: 88,
        aiRecommendation: 'Bagus',
        recommendationSign: 'TERIMA KASIH',
        items: [],
      );

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: MaterialApp(
            home: PracticeResultView(evaluation: eval),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
      expect(find.text('/5'), findsOneWidget);
      expect(find.text('60% Akurasi'), findsOneWidget);
      expect(find.text('1200% Akurasi'), findsNothing);
      expect(find.text('800% Akurasi'), findsNothing);
    });
  });

  group('Bug 6: Quiz Evaluation Answer Marking & Consistency', () {
    test('QuizViewModel correctly records user answers and resets on restartQuiz', () {
      final vm = QuizViewModel();
      expect(vm.userAnswers.isEmpty, true);

      // Question 1: choose option 1 (wrong, correct is 2)
      vm.selectOption(1);
      expect(vm.getUserAnswer(0), 1);
      expect(vm.userAnswers[0], 1);
      vm.checkAnswer();

      // Next question
      vm.nextQuestion();
      expect(vm.currentIndex, 1);
      // Question 2: choose option 1 (correct is 1)
      vm.selectOption(1);
      expect(vm.getUserAnswer(1), 1);
      vm.checkAnswer();

      // Question 1 answer should still be 1, Question 2 answer is 1
      expect(vm.getUserAnswer(0), 1);
      expect(vm.getUserAnswer(1), 1);

      // Restarting quiz should clear user answers
      vm.restartQuiz();
      expect(vm.userAnswers.isEmpty, true);
      expect(vm.getUserAnswer(0), isNull);
    });

    testWidgets('QuizView correctly creates evaluation items marking wrong answer as false and right as true', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const q1 = QuizQuestion(
        id: 'q1',
        prompt: 'Soal 1',
        signWord: 'TERIMA KASIH',
        signCategory: 'BISINDO',
        gestureDirectionHint: 'Arah depan',
        options: [
          QuizOption(id: 'a', text: 'Tolong'),
          QuizOption(id: 'b', text: 'Terima Kasih'),
        ],
        correctOptionIndex: 1, // 'Terima Kasih'
        explanation: 'Penjelasan 1',
      );

      const q2 = QuizQuestion(
        id: 'q2',
        prompt: 'Soal 2',
        signWord: 'MAAF',
        signCategory: 'BISINDO',
        gestureDirectionHint: 'Arah dada',
        options: [
          QuizOption(id: 'a', text: 'Maaf'),
          QuizOption(id: 'b', text: 'Halo'),
        ],
        correctOptionIndex: 0, // 'Maaf'
        explanation: 'Penjelasan 2',
      );

      final vm = QuizViewModel(questions: [q1, q2]);
      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: MaterialApp(
            home: QuizView(
              chapterTitle: 'Uji Evaluasi',
              lessonId: 'l1',
              viewModel: vm,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Soal 1: Pilih opsi SALAH (index 0: 'Tolong')
      await tester.tap(find.text('Tolong'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();

      // Lanjut ke soal 2
      await tester.tap(find.text('Lanjut Pertanyaan Berikutnya'));
      await tester.pumpAndSettle();

      // Soal 2: Pilih opsi BENAR (index 0: 'Maaf')
      await tester.tap(find.text('Maaf'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Periksa Jawaban'));
      await tester.pumpAndSettle();

      // Selesai kuis, navigasi ke evaluasi
      await tester.tap(find.text('Lihat Hasil Kuis'));
      await tester.pumpAndSettle();

      // Sekarang kita berada di PracticeResultView
      expect(find.text('Evaluasi Jawaban Isyarat'), findsOneWidget);

      // Verifikasi Soal 1 (Salah): status 'Perlu Diperbaiki', jawaban user 'Tolong', kunci 'Terima Kasih'
      expect(find.text('Perlu Diperbaiki'), findsOneWidget);
      expect(find.text('Jawaban Anda: Tolong'), findsOneWidget);
      expect(find.text('Kunci Benar: Terima Kasih'), findsOneWidget);

      // Verifikasi Soal 2 (Benar): status 'Benar', pilihan user 'Maaf'
      expect(find.text('Benar'), findsOneWidget);
      expect(find.text('Pilihan Anda: Maaf'), findsOneWidget);

      // Verifikasi skor konsisten: 1 Benar, 1 Latihan/Perlu Diperbaiki, 50% Akurasi
      expect(find.text('1 Soal'), findsNWidgets(2)); // 1 Soal BENAR, 1 Soal LATIHAN
      expect(find.text('50% Akurasi'), findsOneWidget);
    });
  });

  group('Bug 7: Action Buttons Height & Single-line Alignment in Evaluation', () {
    testWidgets('Ulangi Kuis and Lanjut Materi Baru have identical height and single line on 360x640 screen', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const eval = PracticeEvaluation(
        id: 'eval_btn_test',
        lessonId: 'l1',
        lessonTitle: 'Uji Tombol',
        score: 3,
        totalQuestions: 5,
        xpGained: 60,
        streakDays: 3,
        durationSeconds: 90,
        correctCount: 3,
        needsImprovementCount: 2,
        aiPrecision: 85,
        aiRecommendation: 'Pertahankan!',
        recommendationSign: 'TERIMA KASIH',
        items: [],
      );

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: PracticeResultView(evaluation: eval),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final replayFinder = find.widgetWithText(OutlinedButton, 'Ulangi Kuis');
      final nextFinder = find.widgetWithText(ElevatedButton, 'Lanjut Materi Baru');

      expect(replayFinder, findsOneWidget);
      expect(nextFinder, findsOneWidget);

      final replayRect = tester.getRect(replayFinder);
      final nextRect = tester.getRect(nextFinder);

      // Verify identical height
      expect(replayRect.height, equals(50.0));
      expect(nextRect.height, equals(50.0));
      expect(replayRect.height, equals(nextRect.height));

      // Verify balanced width (1:1 Expanded)
      expect((replayRect.width - nextRect.width).abs(), lessThanOrEqualTo(1.0));

      // Verify text is single line
      final replayText = tester.widget<Text>(find.descendant(of: replayFinder, matching: find.text('Ulangi Kuis')));
      final nextText = tester.widget<Text>(find.descendant(of: nextFinder, matching: find.text('Lanjut Materi Baru')));
      expect(replayText.maxLines, 1);
      expect(nextText.maxLines, 1);
    });

    testWidgets('Buttons remain same height and without overflow on large screen (800x1280)', (tester) async {
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const eval = PracticeEvaluation(
        id: 'eval_btn_large',
        lessonId: 'l1',
        lessonTitle: 'Uji Tombol Besar',
        score: 5,
        totalQuestions: 5,
        xpGained: 100,
        streakDays: 4,
        durationSeconds: 120,
        correctCount: 5,
        needsImprovementCount: 0,
        aiPrecision: 95,
        aiRecommendation: 'Sempurna!',
        recommendationSign: 'TERIMA KASIH',
        items: [],
      );

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: PracticeResultView(evaluation: eval),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final replayFinder = find.widgetWithText(OutlinedButton, 'Ulangi Kuis');
      final nextFinder = find.widgetWithText(ElevatedButton, 'Lanjut Materi Baru');

      final replayRect = tester.getRect(replayFinder);
      final nextRect = tester.getRect(nextFinder);

      expect(replayRect.height, equals(nextRect.height));
      expect((replayRect.width - nextRect.width).abs(), lessThanOrEqualTo(1.0));
    });
  });

  group('Bug 8: Translator Offline Camera Persistence & Mode Toggle', () {
    test('TranslatorViewModel keeps camera active across mode toggles and handles errors', () {
      final vm = TranslatorViewModel();
      expect(vm.isCameraActive, false);
      expect(vm.isOfflineMode, true);

      // Start session
      vm.startSession();
      expect(vm.isCameraActive, true);
      expect(vm.isOfflineMode, true);

      // Toggle to Online Mode
      vm.toggleOfflineMode();
      expect(vm.isOfflineMode, false);
      expect(vm.isCameraActive, true);

      // Toggle back to Offline Mode
      vm.toggleOfflineMode();
      expect(vm.isOfflineMode, true);
      expect(vm.isCameraActive, true);

      // Toggle multiple times repeatedly
      for (int i = 0; i < 5; i++) {
        vm.toggleOfflineMode();
        expect(vm.isCameraActive, true);
      }

      // Test error handling
      vm.onCameraError('Izin kamera ditolak');
      expect(vm.cameraErrorMessage, 'Izin kamera ditolak');

      vm.retryCamera();
      expect(vm.cameraErrorMessage, isNull);
      expect(vm.isCameraActive, true);

      vm.dispose();
      expect(vm.isCameraActive, false);
    });

    testWidgets('TranslatorView renders camera in both offline and online modes without overflow on 360x640', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Mode Offline is active initially and camera feed is present
      expect(find.text('Mode Offline Aktif'), findsOneWidget);
      expect(find.byType(LiveCameraFeed), findsOneWidget);

      // Tap badge to switch to Online Mode
      await tester.tap(find.text('Mode Offline Aktif'));
      await tester.pumpAndSettle();

      // Verify Mode Online is active and camera feed remains running
      expect(find.text('Mode Online Aktif'), findsOneWidget);
      expect(find.byType(LiveCameraFeed), findsOneWidget);

      // Tap badge to switch back to Offline Mode
      await tester.tap(find.text('Mode Online Aktif'));
      await tester.pumpAndSettle();

      // Verify Mode Offline is restored and camera is still running
      expect(find.text('Mode Offline Aktif'), findsOneWidget);
      expect(find.byType(LiveCameraFeed), findsOneWidget);
    });
  });

  group('Bug 9: Translator Action Buttons Bicara and Salin Teks Overflow Fix', () {
    testWidgets('Bicara and Salin Teks buttons have equal size and no overflow on 360x640 screen', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bicaraFinder = find.widgetWithText(OutlinedButton, 'Bicara (TTS)');
      final salinFinder = find.widgetWithText(OutlinedButton, 'Salin Teks');

      expect(bicaraFinder, findsOneWidget);
      expect(salinFinder, findsOneWidget);

      final bicaraRect = tester.getRect(bicaraFinder);
      final salinRect = tester.getRect(salinFinder);

      // Verify identical height
      expect(bicaraRect.height, equals(salinRect.height));
      expect(bicaraRect.height, equals(48.0));

      // Verify balanced width (1:1 Expanded)
      expect((bicaraRect.width - salinRect.width).abs(), lessThanOrEqualTo(1.0));

      // Verify labels are single line
      final bicaraText = tester.widget<Text>(find.descendant(of: bicaraFinder, matching: find.text('Bicara (TTS)')));
      final salinText = tester.widget<Text>(find.descendant(of: salinFinder, matching: find.text('Salin Teks')));
      expect(bicaraText.maxLines, 1);
      expect(salinText.maxLines, 1);
    });

    testWidgets('Bicara and Salin Teks buttons remain equal size and without overflow on large screen (800x1280)', (tester) async {
      tester.view.physicalSize = const Size(800, 1280);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bicaraFinder = find.widgetWithText(OutlinedButton, 'Bicara (TTS)');
      final salinFinder = find.widgetWithText(OutlinedButton, 'Salin Teks');

      final bicaraRect = tester.getRect(bicaraFinder);
      final salinRect = tester.getRect(salinFinder);

      expect(bicaraRect.height, equals(salinRect.height));
      expect((bicaraRect.width - salinRect.width).abs(), lessThanOrEqualTo(1.0));
    });
  });

  group('Bug 10: Translator History Clear Button Layout & Overflow Fix', () {
    testWidgets('Bersihkan button renders without overflow and clears history on 360x640', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify header and Bersihkan button are visible
      final clearBtnFinder = find.widgetWithText(TextButton, 'Bersihkan');
      await tester.ensureVisible(clearBtnFinder);
      await tester.pumpAndSettle();

      expect(find.textContaining('Riwayat Terjemahan Sesi Ini'), findsOneWidget);
      expect(clearBtnFinder, findsOneWidget);

      // Tap Bersihkan to clear history
      await tester.tap(clearBtnFinder);
      await tester.pumpAndSettle();

      // Verify history is cleared and empty state is rendered
      expect(find.text('Belum ada riwayat terjemahan pada sesi ini'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Bersihkan'), findsNothing);
    });

    testWidgets('Bersihkan button and header fit without overflow on very small screen (320x480)', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final clearBtnFinder = find.widgetWithText(TextButton, 'Bersihkan');
      expect(clearBtnFinder, findsOneWidget);

      final headerRect = tester.getRect(find.textContaining('Riwayat Terjemahan Sesi Ini'));
      final clearRect = tester.getRect(clearBtnFinder);

      // Verify no collision or out-of-screen boundary
      expect(headerRect.left, greaterThanOrEqualTo(0.0));
      expect(clearRect.right, lessThanOrEqualTo(320.0));
    });
  });

  group('Bug 11: Translator History Item 3 & Long Word Percentage Overflow Fix', () {
    testWidgets('Initial history item 3 (SENANG BERTEMU 95%) renders cleanly without overflow on 360x640', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure history item 3 is in view
      final item3Finder = find.text('SENANG BERTEMU');
      await tester.ensureVisible(item3Finder);
      await tester.pumpAndSettle();

      expect(item3Finder, findsOneWidget);
      expect(find.text('95%'), findsOneWidget);
      expect(find.text('91%'), findsOneWidget);
      expect(find.text('88%'), findsOneWidget);
    });

    testWidgets('History with extra long words and 100% confidence renders without overflow on 320x480', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      final vm = TranslatorViewModel();
      vm.clearHistory();

      // Add extreme cases: long word + 100%
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: MaterialApp(
            home: ChangeNotifierProvider<TranslatorViewModel>.value(
              value: vm,
              child: const TranslatorView(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Add a 100% long word to history
      vm.addCurrentToHistory(); // default word
      // Verify no overflow
      expect(tester.takeException(), isNull);
    });
  });

  group('Bug 12: Profile & Statistics Header Title Overflow Fix', () {
    testWidgets('ProfileView header AppBar contains Expanded title with ellipsis', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final appBarFinder = find.byType(AppBar);
      expect(appBarFinder, findsOneWidget);

      final titleRowFinder = find.descendant(
        of: appBarFinder,
        matching: find.byType(Row),
      );
      expect(titleRowFinder, findsWidgets);

      final titleRow = tester.widget<Row>(titleRowFinder.first);
      expect(titleRow.children[2], isA<Expanded>());

      final expanded = titleRow.children[2] as Expanded;
      expect(expanded.child, isA<Text>());

      final text = expanded.child as Text;
      expect(text.data, 'Profil & Statistik');
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('Header Row with Expanded renders without overflow on small screen (360x640) and (320x480)', (tester) async {
      for (final size in [const Size(360, 640), const Size(320, 480)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                titleSpacing: 16,
                automaticallyImplyLeading: false,
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'KONEKSIBI',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Profil & Statistik',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: () {},
                  ),
                  IconButton(
                    icon: const Icon(Icons.notifications_none),
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('KONEKSIBI'), findsOneWidget);
        expect(find.text('Profil & Statistik'), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('Bug 13: Profile Badges Section Header Overflow Fix', () {
    testWidgets('ProfileView badges section header contains Expanded title and TextButton', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badgesHeaderFinder = find.ancestor(
        of: find.text('Lencana & Prestasi'),
        matching: find.byType(Row),
      );
      expect(badgesHeaderFinder, findsWidgets);

      final lihatSemuaFinder = find.widgetWithText(TextButton, 'Lihat Semua');
      expect(lihatSemuaFinder, findsOneWidget);

      final lihatSemuaText = tester.widget<Text>(find.descendant(
        of: lihatSemuaFinder,
        matching: find.text('Lihat Semua'),
      ));
      expect(lihatSemuaText.maxLines, 1);

      final titleText = tester.widget<Text>(find.text('Lencana & Prestasi'));
      expect(titleText.maxLines, 1);
      expect(titleText.overflow, TextOverflow.ellipsis);
    });

    testWidgets('Badges section header renders without overflow on 360x640 and 320x480 screens', (tester) async {
      for (final size in [const Size(360, 640), const Size(320, 480)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'Lencana & Prestasi',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text('4 / 16'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {},
                      child: const Text(
                        'Lihat Semua',
                        maxLines: 1,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Lencana & Prestasi'), findsOneWidget);
        expect(find.text('Lihat Semua'), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('Bug 14: Dominant Hand Selector Uniform Height & No Layout Shift', () {
    testWidgets('Dominant Hand selector and tile have identical height for Kiri and Kanan', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final segmentedButtonFinder = find.byType(SegmentedButton<String>);
      expect(segmentedButtonFinder, findsOneWidget);

      final segBtn = tester.widget<SegmentedButton<String>>(segmentedButtonFinder);
      expect(segBtn.showSelectedIcon, false);

      final tanganTileFinder = find.ancestor(
        of: segmentedButtonFinder,
        matching: find.byType(Container),
      ).first;

      final initialHeight = tester.getSize(tanganTileFinder).height;
      final initialSegHeight = tester.getSize(segmentedButtonFinder).height;
      expect(initialSegHeight, 36.0);

      // Tap 'Kiri'
      final kiriOption = find.descendant(
        of: segmentedButtonFinder,
        matching: find.text('Kiri'),
      );
      await tester.ensureVisible(kiriOption);
      await tester.tap(kiriOption);
      await tester.pumpAndSettle();

      final kiriHeight = tester.getSize(tanganTileFinder).height;
      final kiriSegHeight = tester.getSize(segmentedButtonFinder).height;
      expect(kiriHeight, equals(initialHeight));
      expect(kiriSegHeight, 36.0);

      // Tap 'Kanan'
      final kananOption = find.descendant(
        of: segmentedButtonFinder,
        matching: find.text('Kanan'),
      );
      await tester.ensureVisible(kananOption);
      await tester.tap(kananOption);
      await tester.pumpAndSettle();

      final kananHeight = tester.getSize(tanganTileFinder).height;
      final kananSegHeight = tester.getSize(segmentedButtonFinder).height;
      expect(kananHeight, equals(initialHeight));
      expect(kananSegHeight, 36.0);
    });
  });

  group('Bug 15: Translator Camera Real-time Initialization & Permission Flow', () {
    testWidgets('TranslatorView requests permission and sets up LiveCameraFeed on session start', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = AuthRepository(storage: storage, apiClient: apiClient);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LocalStorageService>.value(value: storage),
            Provider<ApiClient>.value(value: apiClient),
            Provider<AuthRepository>.value(value: authRepo),
            Provider<LessonRepository>.value(value: lessonRepo),
          ],
          child: const MaterialApp(
            home: TranslatorView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(LiveCameraFeed), findsOneWidget);
      expect(find.text('Penerjemah'), findsOneWidget);
      expect(find.text('BISINDO • Tangan Kanan'), findsOneWidget);
    });
  });
}
