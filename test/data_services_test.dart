import 'package:flutter_test/flutter_test.dart';
import 'package:isyarat/data/models/lesson_dto.dart';
import 'package:isyarat/data/models/quiz_result_dto.dart';
import 'package:isyarat/data/models/sign_dto.dart';
import 'package:isyarat/data/models/user_dto.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/app_config.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Domain & DTO Conversions', () {
    test('UserDto converts to Domain User correctly', () {
      const dto = UserDto(
        id: '1',
        nama: 'Surya',
        email: 'surya@isyarat.id',
        passwordHash: 'hash123',
        dibuatPada: '2026-11-02T10:00:00.000Z',
      );

      final domain = dto.toDomain();
      expect(domain.id, '1');
      expect(domain.nama, 'Surya');
      expect(domain.email, 'surya@isyarat.id');
      expect(domain.passwordHash, 'hash123');

      final backToDto = UserDto.fromDomain(domain);
      expect(backToDto.id, dto.id);
      expect(backToDto.email, dto.email);
    });

    test('LessonDto & SignDto convert to Domain correctly', () {
      const signDto = SignDto(
        id: 's1',
        label: 'A',
        gambarUrl: 'assets/images/a.png',
        deskripsiGerakan: 'Kepalkan tangan, jempol tegak di sisi jari telunjuk.',
        kategori: 'Abjad',
      );

      const lessonDto = LessonDto(
        id: 'l1',
        kategori: 'Abjad',
        judul: 'Pengenalan Huruf A-E',
        signs: [signDto],
        urutan: 1,
        isCompleted: true,
      );

      final lesson = lessonDto.toDomain();
      expect(lesson.id, 'l1');
      expect(lesson.signs.length, 1);
      expect(lesson.signs.first.label, 'A');
      expect(lesson.isCompleted, true);

      final backToDto = LessonDto.fromDomain(lesson);
      expect(backToDto.signs.first.label, 'A');
    });

    test('QuizResultDto calculates percentage and pass state correctly', () {
      const resultDto = QuizResultDto(
        id: 'r1',
        lessonId: 'l1',
        skor: 8,
        totalSoal: 10,
        waktu: '2026-11-02T12:00:00.000Z',
      );

      final result = resultDto.toDomain();
      expect(result.persentase, 80.0);
      expect(result.isPassed, true);
    });
  });

  group('LocalStorageService', () {
    late LocalStorageService storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      storage = LocalStorageService(prefs);
    });

    test('User session lifecycle (save, get, clear)', () async {
      expect(storage.isLoggedIn, false);
      expect(storage.getUser(), isNull);

      const user = UserDto(
        id: '101',
        nama: 'Aisyah',
        email: 'aisyah@isyarat.id',
        passwordHash: 'dummyhash',
        dibuatPada: '2026-11-02T10:00:00.000Z',
      );

      await storage.saveUser(user);
      expect(storage.isLoggedIn, true);

      final retrieved = storage.getUser();
      expect(retrieved, isNotNull);
      expect(retrieved!.nama, 'Aisyah');
      expect(retrieved.email, 'aisyah@isyarat.id');

      await storage.clearSession();
      expect(storage.isLoggedIn, false);
      expect(storage.getUser(), isNull);
    });

    test('Cache offline lessons and signs', () async {
      expect(storage.getCachedLessons(), isNull);
      expect(storage.getCachedSigns(), isNull);

      const lesson = LessonDto(
        id: 'l1',
        kategori: 'Abjad',
        judul: 'Pelajaran 1',
        signs: [],
        urutan: 1,
      );

      const sign = SignDto(
        id: 's1',
        label: 'HALO',
        gambarUrl: 'halo.png',
        deskripsiGerakan: 'Lambaikan tangan',
      );

      await storage.saveCachedLessons([lesson]);
      await storage.saveCachedSigns([sign]);

      final cachedLessons = storage.getCachedLessons();
      final cachedSigns = storage.getCachedSigns();

      expect(cachedLessons?.length, 1);
      expect(cachedLessons?.first.judul, 'Pelajaran 1');

      expect(cachedSigns?.length, 1);
      expect(cachedSigns?.first.label, 'HALO');
    });

    test('Settings and confidence threshold', () async {
      expect(storage.getConfidenceThreshold(), AppConfig.defaultConfidenceThreshold);

      await storage.setConfidenceThreshold(0.85);
      expect(storage.getConfidenceThreshold(), 0.85);

      await storage.setThemeMode('dark');
      expect(storage.getThemeMode(), 'dark');
    });

    test('Completed lesson IDs tracking', () async {
      expect(storage.getCompletedLessonIds().isEmpty, true);

      await storage.markLessonCompleted('lesson_1');
      await storage.markLessonCompleted('lesson_2');

      final completed = storage.getCompletedLessonIds();
      expect(completed.contains('lesson_1'), true);
      expect(completed.contains('lesson_2'), true);
      expect(completed.length, 2);
    });
  });

  group('ApiClient Crypto & Config', () {
    test('Password hashing produces consistent SHA-256 output', () {
      final hash1 = ApiClient.hashPassword('rahasia123');
      final hash2 = ApiClient.hashPassword('rahasia123');
      final hashDiff = ApiClient.hashPassword('lainnya123');

      expect(hash1, hash2);
      expect(hash1, isNot(hashDiff));
      expect(hash1.length, 64); // SHA-256 hex string length
    });
  });
}

