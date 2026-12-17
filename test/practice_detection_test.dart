import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/lesson.dart';
import 'package:isyarat/domain/models/practice_evaluation.dart';
import 'package:isyarat/domain/models/sign.dart';
import 'package:isyarat/ui/features/practice/view_models/practice_camera_view_model.dart';
import 'package:isyarat/ui/features/practice/view_models/practice_result_view_model.dart';
import 'package:isyarat/ui/features/practice/views/practice_camera_view.dart';
import 'package:isyarat/ui/features/practice/views/practice_result_view.dart';
import 'package:isyarat/ui/features/practice/widgets/camera_permission_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;
  late LessonRepository lessonRepo;
  late AuthRepository authRepo;
  late GestureDetectionService gestureService;

  const sampleSign1 = Sign(
    id: 's1',
    label: 'TERIMA KASIH',
    gambarUrl: '',
    deskripsiGerakan: 'Sentuh dagu dengan ujung jari lalu ayunkan ke depan.',
  );

  const sampleSign2 = Sign(
    id: 's2',
    label: 'HALO',
    gambarUrl: '',
    deskripsiGerakan: 'Lambaikan tangan kanan terbuka ke arah depan.',
  );

  const sampleLesson = Lesson(
    id: 'l_test_practice',
    kategori: 'Salam',
    judul: 'Latihan Kamera Gerakan Salam',
    urutan: 1,
    signs: [sampleSign1, sampleSign2],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'key_current_user':
          '{"id":"u1","nama":"Surya","email":"surya@test.com","passwordHash":"","dibuatPada":"2026-11-02T10:00:00.000Z"}',
    });
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
    lessonRepo = LessonRepository(storage: storage, apiClient: ApiClient());
    authRepo = AuthRepository(storage: storage, apiClient: ApiClient());
    gestureService = GestureDetectionService();
  });

  tearDown(() {
    gestureService.stopDetection();
  });

  group('GestureDetectionService Tests', () {
    test('Initial state is not initialized and has default values', () {
      expect(gestureService.state.isCameraInitialized, false);
      expect(gestureService.state.isFrontCamera, true);
      expect(gestureService.state.isFlashOn, false);
      expect(gestureService.state.isAudioPromptEnabled, true);
    });

    test('startDetection sets target sign and activates stream timer', () async {
      gestureService.startDetection(target: sampleSign1);
      expect(gestureService.state.isCameraInitialized, true);
      expect(gestureService.targetSign?.label, 'TERIMA KASIH');

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(gestureService.state.currentSkeleton, isNotNull);
      expect(gestureService.state.currentSkeleton!.landmarks.length, 21);
      expect(gestureService.state.fps, 30);
    });

    test('Camera controls toggle flash, front/back camera, and audio guidance', () {
      gestureService.toggleFlash();
      expect(gestureService.state.isFlashOn, true);
      gestureService.toggleFlash();
      expect(gestureService.state.isFlashOn, false);

      gestureService.switchCamera();
      expect(gestureService.state.isFrontCamera, false);
      gestureService.switchCamera();
      expect(gestureService.state.isFrontCamera, true);

      gestureService.toggleAudioPrompt();
      expect(gestureService.state.isAudioPromptEnabled, false);
    });

    test('stopDetection cleans up state', () {
      gestureService.startDetection(target: sampleSign1);
      gestureService.stopDetection();
      expect(gestureService.state.isCameraInitialized, false);
      expect(gestureService.state.currentSkeleton, isNull);
    });
  });

  group('PracticeCameraViewModel Tests', () {
    test('Initialization and step progression works correctly', () {
      final vm = PracticeCameraViewModel(
        gestureDetectionService: gestureService,
        lessonRepository: lessonRepo,
        localStorageService: storage,
        lesson: sampleLesson,
      );

      vm.startSession();
      expect(vm.currentSignIndex, 0);
      expect(vm.currentSign.label, 'TERIMA KASIH');
      expect(vm.totalSigns, 2);
      expect(vm.hasNext, true);
      expect(vm.hasPrevious, false);

      vm.nextSign();
      expect(vm.currentSignIndex, 1);
      expect(vm.currentSign.label, 'HALO');
      expect(vm.hasNext, false);
      expect(vm.hasPrevious, true);

      expect(vm.isBookmarked, false);
      vm.toggleBookmark();
      expect(vm.isBookmarked, true);

      final eval = vm.generateEvaluationResult();
      expect(eval.lessonId, sampleLesson.id);
      expect(eval.lessonTitle, sampleLesson.judul);
      expect(eval.items.isNotEmpty, true);
      expect(eval.xpGained, greaterThan(0));
    });

    test('F-06: generateEvaluationResult does not duplicate items and only records session signs', () {
      final vm = PracticeCameraViewModel(
        lesson: sampleLesson,
        lessonRepository: lessonRepo,
        gestureDetectionService: gestureService,
        localStorageService: storage,
      );
      vm.startSession();
      vm.nextSign();

      final eval = vm.generateEvaluationResult();
      expect(eval.items.length, sampleLesson.signs.length);

      // Verify each signId in items is unique
      final signIds = eval.items.map((i) => i.signId).toSet();
      expect(signIds.length, eval.items.length);
      expect(eval.items.any((i) => i.signLabel == 'Sama-sama'), false);
    });
  });

  group('PracticeResultViewModel Tests', () {
    test('Marks lesson completed if accuracy >= 70%', () async {
      const evaluation = PracticeEvaluation(
        source: PracticeEvaluationSource.cameraPractice,
        id: 'eval_1',
        lessonId: 'l_test_practice',
        lessonTitle: 'Latihan Kamera Gerakan Salam',
        score: 8,
        totalQuestions: 10,
        xpGained: 160,
        streakDays: 6,
        durationSeconds: 165,
        correctCount: 8,
        needsImprovementCount: 2,
        aiPrecision: 85,
        aiRecommendation: 'Latih kembali gestur dua tangan...',
        recommendationSign: 'Sama-sama',
        items: [],
      );

      final vm = PracticeResultViewModel(
        evaluation: evaluation,
        lessonRepository: lessonRepo,
        localStorageService: storage,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.isSaved, true);
    });
  });

  group('Fase 5 Widgets Conformance Tests', () {
    testWidgets('CameraPermissionDialog renders 100% on-device guarantee and actions', (tester) async {
      bool granted = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CameraPermissionDialog(
              onGrantPermission: () => granted = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Keamanan & Aksesibilitas'), findsOneWidget);
      expect(find.text('Privasi Terjaga 100% On-Device'), findsOneWidget);
      expect(find.text('Izinkan Akses Kamera untuk Deteksi Isyarat AI'), findsOneWidget);
      expect(find.text('100% Pemrosesan Lokal (On-Device)'), findsOneWidget);
      expect(find.text('Tidak Ada Rekaman Disimpan'), findsOneWidget);
      expect(find.text('Izinkan Akses Kamera'), findsOneWidget);

      await tester.ensureVisible(find.text('Izinkan Akses Kamera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Izinkan Akses Kamera'));
      await tester.pump();
      expect(granted, true);
    });

    testWidgets('PracticeCameraView (Layar 7) renders HUD, viewport, and action buttons', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GestureDetectionService>.value(value: gestureService),
            Provider<LessonRepository>.value(value: lessonRepo),
            Provider<LocalStorageService>.value(value: storage),
          ],
          child: const MaterialApp(
            home: PracticeCameraView(lesson: sampleLesson),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('MODUL BELAJAR'), findsOneWidget);
      expect(find.text('MODE OFFLINE AKTIF'), findsOneWidget);
      expect(find.text('Latihan 1 dari 2'), findsOneWidget);
      expect(find.text('TERIMA KASIH'), findsOneWidget);
      expect(find.text('Pelacakan Aktif: Tangan Kanan'), findsOneWidget);
      expect(find.text('Lanjut Gerakan Berikutnya'), findsOneWidget);
      expect(find.text('Coba Ulangi'), findsOneWidget);
      expect(find.text('Rekam Contoh'), findsOneWidget);

      gestureService.stopDetection();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('PracticeResultView (Layar 8) renders donut score, metric trio, and items', (tester) async {
      const evaluation = PracticeEvaluation(
        source: PracticeEvaluationSource.cameraPractice,
        id: 'eval_full',
        lessonId: 'l_test_practice',
        lessonTitle: 'Latihan Kamera Gerakan Salam',
        score: 8,
        totalQuestions: 10,
        xpGained: 160,
        streakDays: 6,
        durationSeconds: 165,
        correctCount: 8,
        needsImprovementCount: 2,
        aiPrecision: 85,
        aiRecommendation: 'Latih kembali gestur dua tangan pada kata "Sama-sama" di kamera pintar.',
        recommendationSign: 'Sama-sama',
        items: [
          SignEvaluationItem(
            signId: 's1',
            signLabel: 'Terima Kasih',
            category: 'Isyarat Kata',
            userAnswer: 'Terima Kasih',
            correctAnswer: 'Terima Kasih',
            isCorrect: true,
            accuracy: 0.92,
            feedback: 'Posisi telapak tangan dan arah ayunan sesuai dengan BISINDO baku.',
          ),
          SignEvaluationItem(
            signId: 's2',
            signLabel: 'Sama-sama',
            category: 'Percakapan Sopan',
            userAnswer: 'Maaf',
            correctAnswer: 'Sama-sama',
            isCorrect: false,
            accuracy: 0.62,
            feedback: 'Akurasi telapak: 62% • Arah sapuan salah',
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<LessonRepository>.value(value: lessonRepo),
            Provider<LocalStorageService>.value(value: storage),
            Provider<AuthRepository>.value(value: authRepo),
          ],
          child: const MaterialApp(
            home: PracticeResultView(evaluation: evaluation),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hasil Evaluasi Praktik'), findsOneWidget);
      expect(find.text('Pencapaian Luar Biasa!'), findsOneWidget);
      expect(find.text('Hebat Sekali, Surya! 🎉'), findsOneWidget);
      expect(find.text('80% Akurasi'), findsOneWidget);
      expect(find.text('+160 XP'), findsOneWidget);
      expect(find.text('6 Hari'), findsOneWidget);
      expect(find.text('2m 45d'), findsOneWidget);
      expect(find.text('REKOMENDASI AI GURU'), findsOneWidget);
      expect(find.text('Evaluasi Jawaban Isyarat'), findsOneWidget);
      expect(find.text('"Terima Kasih"'), findsOneWidget);
      expect(find.text('"Sama-sama"'), findsOneWidget);
      expect(find.text('Benar'), findsOneWidget);
      expect(find.text('Perlu Diperbaiki'), findsOneWidget);
      expect(find.text('Ulangi Kuis'), findsOneWidget);
      expect(find.text('Lanjut Materi Baru'), findsOneWidget);
    });
  });
}
