import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/lesson.dart';
import 'package:isyarat/domain/models/sign.dart';
import 'package:isyarat/ui/features/dictionary/view_models/dictionary_view_model.dart';
import 'package:isyarat/ui/features/dictionary/view_models/sign_detail_view_model.dart';
import 'package:isyarat/ui/features/dictionary/views/dictionary_view.dart';
import 'package:isyarat/ui/features/dictionary/views/sign_detail_view.dart';
import 'package:isyarat/ui/features/lessons/view_models/lesson_detail_view_model.dart';
import 'package:isyarat/ui/features/lessons/view_models/lesson_list_view_model.dart';
import 'package:isyarat/ui/features/lessons/views/lesson_detail_view.dart';
import 'package:isyarat/ui/features/lessons/views/lesson_list_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;
  late LessonRepository lessonRepo;
  late DictionaryRepository dictRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);
    lessonRepo = LessonRepository(
      storage: storage,
      apiClient: ApiClient(),
    );
    dictRepo = DictionaryRepository(
      storage: storage,
      apiClient: ApiClient(),
    );
  });

  group('LessonRepository & LessonListViewModel Tests', () {
    test('LessonRepository returns default BISINDO lessons when empty', () async {
      final lessons = await lessonRepo.getLessons();
      expect(lessons.isNotEmpty, true);
      expect(lessons.any((l) => l.kategori == 'Abjad'), true);
      expect(lessons.any((l) => l.kategori == 'Angka'), true);
      expect(lessons.any((l) => l.kategori == 'Ungkapan'), true);
    });

    test('Marking one sign completed updates module progress per sign', () async {
      final lessons = await lessonRepo.getLessons();
      final target = lessons.first;
      final sign = target.signs.first;

      final nowDone =
          await lessonRepo.toggleSignCompleted(lesson: target, sign: sign);
      expect(nowDone, true);
      expect(
        await lessonRepo.getProgressForLesson(target),
        1 / target.signs.length,
      );

      // Toggle lagi membatalkan tanda selesai isyarat itu.
      final undone =
          await lessonRepo.toggleSignCompleted(lesson: target, sign: sign);
      expect(undone, false);
      expect(await lessonRepo.getProgressForLesson(target), 0.0);
    });

    test('LessonListViewModel filters by category', () async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);
      await vm.fetchLessons();

      expect(vm.lessons.isNotEmpty, true);
      expect(vm.selectedCategory, 'Semua');
      expect(vm.filteredLessons.length, vm.lessons.length);

      vm.setCategory('Abjad');
      expect(vm.filteredLessons.every((l) => l.kategori == 'Abjad'), true);
    });

    test('F-05: Repeated fetchLessons does not duplicate lessons and filteredLessons has unique ids', () async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);
      await vm.fetchLessons();
      final initialCount = vm.lessons.length;

      // Re-fetch multiple times
      await vm.fetchLessons();
      await vm.fetchLessons();
      expect(vm.lessons.length, initialCount);

      // Verify all lesson ids are unique
      final ids = vm.lessons.map((l) => l.id).toSet();
      expect(ids.length, vm.lessons.length);

      // Test category filtering deduplication
      vm.setCategory('Dasar');
      final dasarIds = vm.filteredLessons.map((l) => l.id).toSet();
      expect(dasarIds.length, vm.filteredLessons.length);
    });

    test('F-04: Default BISINDO lessons have distinct sign guide data and steps', () async {
      final lessons = await lessonRepo.getLessons();
      final abjadLesson = lessons.firstWhere((l) => l.kategori == 'Abjad');
      final signA = abjadLesson.signs.firstWhere((s) => s.label == 'A');
      final signB = abjadLesson.signs.firstWhere((s) => s.label == 'B');

      expect(signA.arahGerak, isNotNull);
      expect(signB.arahGerak, isNotNull);
      expect(signA.arahGerak, isNot(equals(signB.arahGerak)));

      expect(signA.langkahPanduan, isNotNull);
      expect(signA.langkahPanduan!.length, greaterThanOrEqualTo(2));
      expect(signB.langkahPanduan, isNotNull);
      expect(signB.langkahPanduan!.length, greaterThanOrEqualTo(2));
      expect(signA.langkahPanduan!.first.description, isNot(equals(signB.langkahPanduan!.first.description)));
    });

    test('LessonRepository & LessonListViewModel menghitung dan menyimpan persentase progres modul', () async {
      final vm = LessonListViewModel(lessonRepository: lessonRepo);
      await vm.fetchLessons();

      final targetLesson = vm.lessons.firstWhere((l) => !l.isCompleted,
          orElse: () => vm.lessons.last.copyWith(isCompleted: false));
      // Progres per isyarat: tandai 3 isyarat pertama selesai.
      for (final sign in targetLesson.signs.take(3)) {
        await lessonRepo.markSignCompleted(lesson: targetLesson, sign: sign);
      }

      final expected = 3 / targetLesson.signs.length;
      final progress = await lessonRepo.getProgressForLesson(targetLesson);
      expect(progress, expected);

      await vm.fetchLessons();
      expect(vm.getProgressForLesson(targetLesson), expected);

      // Semua isyarat selesai = modul 100%.
      for (final sign in targetLesson.signs) {
        await lessonRepo.markSignCompleted(lesson: targetLesson, sign: sign);
      }
      expect(await lessonRepo.getProgressForLesson(targetLesson), 1.0);
    });
  });

  group('LessonDetailViewModel Tests', () {
    test('LessonDetailViewModel navigates steps and toggles mirror & speed', () {
      final vm = LessonDetailViewModel(lessonRepository: lessonRepo);
      const sampleLesson = Lesson(
        id: 'sample_1',
        kategori: 'Abjad',
        judul: 'Uji Coba',
        urutan: 1,
        signs: [
          Sign(id: 's1', label: 'A', gambarUrl: '', deskripsiGerakan: 'Gerakan A'),
          Sign(id: 's2', label: 'B', gambarUrl: '', deskripsiGerakan: 'Gerakan B'),
        ],
      );

      vm.init(sampleLesson);
      expect(vm.currentSign?.label, 'A');
      expect(vm.hasPrevious, false);
      expect(vm.hasNext, true);
      expect(vm.isCurrentSignCompleted, false);
      expect(vm.modulePercent, 0);

      // Lanjut menandai isyarat yang ditinggalkan selesai otomatis
      // (keputusan Azis 17 Desember 2026): A selesai, persen naik.
      vm.nextSign();
      expect(vm.currentSign?.label, 'B');
      expect(vm.hasPrevious, true);
      expect(vm.hasNext, false);
      expect(vm.completedSignCount, 1);
      expect(vm.modulePercent, 50);

      // Sebelumnya tidak mengubah status selesai apa pun.
      vm.previousSign();
      expect(vm.currentSign?.label, 'A');
      expect(vm.isCurrentSignCompleted, true);
      expect(vm.modulePercent, 50);

      vm.toggleSpeed();
      expect(vm.playbackSpeed, 0.5);

      vm.toggleMirrorMode();
      expect(vm.isMirrorMode, true);
    });
  });

  group('DictionaryRepository & DictionaryViewModel Tests', () {
    test('DictionaryRepository provides signs and handles bookmarks', () async {
      final signs = await dictRepo.getSigns();
      expect(signs.isNotEmpty, true);

      final firstId = signs.first.id;
      expect(dictRepo.isBookmarked(firstId), false);

      await dictRepo.toggleBookmark(firstId);
      expect(dictRepo.isBookmarked(firstId), true);

      await dictRepo.toggleBookmark(firstId);
      expect(dictRepo.isBookmarked(firstId), false);
    });

    test('DictionaryViewModel search and alphabet filter', () async {
      final vm = DictionaryViewModel(dictionaryRepository: dictRepo);
      await vm.fetchSigns();

      vm.setSearchQuery('Terima Kasih');
      expect(vm.filteredSigns.any((s) => s.label.contains('Terima Kasih')), true);

      vm.setSearchQuery('');
      vm.setLetter('T');
      expect(vm.filteredSigns.every((s) => s.label.startsWith('T')), true);
    });

    test('DictionaryViewModel CRUD kamus tersimpan dan catatan', () async {
      final vm = DictionaryViewModel(dictionaryRepository: dictRepo);
      await vm.fetchSigns();

      // Create
      await vm.saveSign('dict_terima_kasih', catatan: 'Penting diingat');
      expect(vm.isBookmarked('dict_terima_kasih'), true);

      // Read note
      expect(vm.getNote('dict_terima_kasih'), 'Penting diingat');

      // Update
      await vm.updateNote('dict_terima_kasih', 'Catatan diperbarui');
      expect(vm.getNote('dict_terima_kasih'), 'Catatan diperbarui');

      // Delete
      await vm.deleteSavedSign('dict_terima_kasih');
      expect(vm.isBookmarked('dict_terima_kasih'), false);
      expect(vm.getNote('dict_terima_kasih'), '');
    });
  });

  group('Fase 4 Widgets Conformance Tests', () {
    testWidgets('LessonListView renders categories and continue card', (tester) async {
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

      expect(find.text('Belajar'), findsOneWidget);
      expect(find.text('Kategori Materi Belajar'), findsOneWidget);
      expect(find.text('Semua'), findsOneWidget);
      expect(find.text('Dasar'), findsOneWidget);
      expect(find.text('Praktik Kamera AI'), findsOneWidget);
      expect(find.text('Kuis Pemahaman BISINDO'), findsOneWidget);
      expect(find.text('Mulai Kuis Sekarang'), findsOneWidget);
    });

    testWidgets('LessonListView notification button opens NotificationBottomSheet', (tester) async {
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

      expect(find.text('Pemberitahuan'), findsOneWidget);
    });

    testWidgets('LessonDetailView renders sign details and controls', (tester) async {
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

      expect(find.text('Detail Pelajaran Isyarat'), findsOneWidget);
      expect(find.text('TERIMA KASIH'), findsOneWidget);
      expect(find.text('Ilustrasi'), findsOneWidget);
      expect(find.text('Cermin Video'), findsOneWidget);
      expect(find.text('Panduan Gerak Langkah demi Langkah'), findsOneWidget);
      expect(find.text('Kuis Pemahaman Modul'), findsOneWidget);
      expect(find.text('Mulai Kuis Bab Ini'), findsOneWidget);

      // F-13: Sebelumnya disabled on first sign, and Tandai Selesai on last sign
      final prevBtn = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Sebelumnya'),
      );
      expect(prevBtn.onPressed, isNull);
      expect(find.text('Tandai Selesai ✓'), findsOneWidget);
    });

    testWidgets('DictionaryView renders search and cards', (tester) async {
      final vm = DictionaryViewModel(dictionaryRepository: dictRepo);

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<DictionaryViewModel>.value(
            value: vm,
            child: const DictionaryView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kamus Isyarat'), findsOneWidget);
      expect(find.text('Semua BISINDO'), findsOneWidget);
      expect(find.text('Cari Lewat Kamera (Gestur ke Kata)'), findsOneWidget);

      // F-11: Feature capability badges and neutral thumbnails
      expect(find.text('Video 3D'), findsWidgets);
      expect(find.text('Deteksi AI'), findsWidgets);
    });

    testWidgets('SignDetailView renders perspective pills and video controls', (tester) async {
      final vm = SignDetailViewModel(dictionaryRepository: dictRepo);
      const sign = Sign(
        id: 'test_s1',
        label: 'TERIMA KASIH',
        gambarUrl: '',
        deskripsiGerakan: 'Ungkapan terima kasih santun.',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<SignDetailViewModel>.value(
            value: vm,
            child: const SignDetailView(sign: sign),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Detail Kamus Isyarat'), findsOneWidget);
      expect(find.text('TERIMA KASIH'), findsOneWidget);
      expect(find.text('Latih di Kamera AI'), findsOneWidget);
      expect(find.text('Catatan Budaya Komunitas Tuli'), findsOneWidget);
    });
  });
}

