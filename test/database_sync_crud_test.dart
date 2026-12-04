import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/api_client.dart';
import 'package:isyarat/data/services/database_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/user.dart';
import 'package:isyarat/ui/features/profile/view_models/profile_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late DatabaseService dbService;
  late UserRepository userRepo;
  late DictionaryRepository dictRepo;
  late LessonRepository lessonRepo;
  late LocalStorageService storage;
  late AuthRepository authRepo;

  setUp(() async {
    // Gunakan in-memory SQLite database asli untuk setiap test
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          // 1. users
          await database.execute('''
            CREATE TABLE users (
              id TEXT PRIMARY KEY,
              nama TEXT NOT NULL,
              email TEXT NOT NULL,
              password_hash TEXT,
              created_at TEXT NOT NULL,
              total_xp INTEGER DEFAULT 0,
              current_level INTEGER DEFAULT 1,
              current_tier TEXT DEFAULT 'Tier I',
              current_streak INTEGER DEFAULT 0,
              max_streak INTEGER DEFAULT 0,
              last_active_date TEXT
            )
          ''');

          // 2. lessons
          await database.execute('''
            CREATE TABLE lessons (
              id TEXT PRIMARY KEY,
              judul TEXT NOT NULL,
              kategori TEXT NOT NULL,
              urutan INTEGER DEFAULT 0,
              total_signs INTEGER DEFAULT 0
            )
          ''');

          // 3. lesson_progress
          await database.execute('''
            CREATE TABLE lesson_progress (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              lesson_id TEXT NOT NULL,
              is_completed INTEGER DEFAULT 0,
              last_sign_index INTEGER DEFAULT 0,
              completed_at TEXT,
              UNIQUE(user_id, lesson_id)
            )
          ''');

          // 4. signs
          await database.execute('''
            CREATE TABLE signs (
              id TEXT PRIMARY KEY,
              label TEXT NOT NULL,
              kategori TEXT NOT NULL,
              dialek TEXT DEFAULT 'Semua BISINDO',
              deskripsi_gerakan TEXT,
              gambar_url TEXT,
              video_url TEXT,
              kesulitan INTEGER DEFAULT 1
            )
          ''');

          // 5. saved_signs
          await database.execute('''
            CREATE TABLE saved_signs (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              sign_id TEXT NOT NULL,
              catatan TEXT,
              saved_at TEXT NOT NULL,
              UNIQUE(user_id, sign_id)
            )
          ''');

          // 6. study_sessions
          await database.execute('''
            CREATE TABLE study_sessions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              tanggal TEXT NOT NULL,
              durasi_detik INTEGER DEFAULT 0,
              xp_diperoleh INTEGER DEFAULT 0,
              target_harian_menit INTEGER DEFAULT 15,
              target_terpenuhi INTEGER DEFAULT 0
            )
          ''');

          // 7. practice_history
          await database.execute('''
            CREATE TABLE practice_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              tipe TEXT NOT NULL,
              sign_id TEXT,
              akurasi REAL DEFAULT 0.0,
              status_sukses INTEGER DEFAULT 1,
              xp_earned INTEGER DEFAULT 0,
              timestamp TEXT NOT NULL
            )
          ''');

          // 8. user_badges
          await database.execute('''
            CREATE TABLE user_badges (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT NOT NULL,
              badge_id TEXT NOT NULL,
              title TEXT NOT NULL,
              description TEXT,
              tier TEXT DEFAULT 'Perunggu',
              icon_name TEXT DEFAULT 'emoji_events',
              is_unlocked INTEGER DEFAULT 0,
              unlocked_at TEXT,
              is_displayed INTEGER DEFAULT 1,
              UNIQUE(user_id, badge_id)
            )
          ''');

          // 9. app_preferences
          await database.execute('''
            CREATE TABLE app_preferences (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );

    dbService = DatabaseService(db);
    userRepo = UserRepository(databaseService: dbService);

    SharedPreferences.setMockInitialValues({
      'key_current_user':
          '{"id":"u_test","nama":"Budi Santoso","email":"budi@isyarat.app","passwordHash":"","dibuatPada":"2024-01-15T10:00:00.000Z"}',
      'key_completed_lessons': ['l1', 'l2'],
      'key_bookmarked_signs': ['s1', 's2'],
      'key_daily_streak': 18,
    });
    final prefs = await SharedPreferences.getInstance();
    storage = LocalStorageService(prefs);

    authRepo = AuthRepository(
      storage: storage,
      apiClient: ApiClient(),
      userRepository: userRepo,
    );

    dictRepo = DictionaryRepository(
      storage: storage,
      apiClient: ApiClient(),
      databaseService: dbService,
    );

    lessonRepo = LessonRepository(
      storage: storage,
      apiClient: ApiClient(),
      databaseService: dbService,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Tugas 13: Audit & Sinkronisasi Database SQLite KONEKSIBI', () {
    test('1. Skema 9 Tabel SQLite Terverifikasi Lengkap', () async {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      );
      final tableNames = tables.map((t) => t['name'] as String).toSet();

      expect(tableNames.contains('users'), isTrue);
      expect(tableNames.contains('lessons'), isTrue);
      expect(tableNames.contains('lesson_progress'), isTrue);
      expect(tableNames.contains('signs'), isTrue);
      expect(tableNames.contains('saved_signs'), isTrue);
      expect(tableNames.contains('study_sessions'), isTrue);
      expect(tableNames.contains('practice_history'), isTrue);
      expect(tableNames.contains('user_badges'), isTrue);
      expect(tableNames.contains('app_preferences'), isTrue);
      expect(tableNames.length, 9);
    });

    test('2. CRUD Users & Format Tanggal Bergabung', () async {
      final user = User(
        id: 'u_test',
        nama: 'Budi Santoso',
        email: 'budi@isyarat.app',
        passwordHash: 'hash123',
        dibuatPada: DateTime(2024, 1, 15),
      );

      // Create
      await userRepo.saveUser(user);

      // Read
      final fetched = await userRepo.getUserById('u_test');
      expect(fetched, isNotNull);
      expect(fetched!.nama, 'Budi Santoso');
      expect(fetched.email, 'budi@isyarat.app');

      // Update
      final updatedUser = User(
        id: 'u_test',
        nama: 'Budi Santoso Updated',
        email: 'budi.baru@isyarat.app',
        passwordHash: 'hash123',
        dibuatPada: DateTime(2024, 1, 15),
      );
      await userRepo.updateUser(updatedUser);

      final fetchedUpdated = await userRepo.getUserById('u_test');
      expect(fetchedUpdated!.nama, 'Budi Santoso Updated');
      expect(fetchedUpdated.email, 'budi.baru@isyarat.app');
    });

    test('3. CRUD Kamus Tersimpan (Saved Signs) & Filter Dialek', () async {
      // Inisialisasi kosakata di tabel signs
      await db.insert('signs', {
        'id': 'sign_a',
        'label': 'A',
        'kategori': 'Alfabet',
        'dialek': 'Semua BISINDO',
        'deskripsi_gerakan': 'Bentuk kepalan tangan tegak dengan ibu jari merapat di sisi.',
        'kesulitan': 1,
      });
      await db.insert('signs', {
        'id': 'sign_halo_jkt',
        'label': 'Halo Jakarta',
        'kategori': 'Percakapan',
        'dialek': 'Jakarta',
        'deskripsi_gerakan': 'Lambaikan tangan kanan terbuka ke samping pelipis.',
        'kesulitan': 1,
      });

      // 1. Create (Insert bookmark dengan catatan)
      await dbService.insertSavedSign(
        'u_test',
        'sign_a',
        catatan: 'Perlu latihan posisi jempol',
      );

      // 2. Read (Query join tabel signs)
      final savedList = await dbService.getSavedSigns('u_test');
      expect(savedList.length, 1);
      expect(savedList.first['label'], 'A');
      expect(savedList.first['catatan'], 'Perlu latihan posisi jempol');
      expect(savedList.first['dialek'], 'Semua BISINDO');

      // 3. Update (Ubah catatan kosakata tersimpan)
      await dbService.updateSavedSignNote('u_test', 'sign_a', 'Catatan diperbarui: jempol sudah tepat');
      final updatedList = await dbService.getSavedSigns('u_test');
      expect(updatedList.first['catatan'], 'Catatan diperbarui: jempol sudah tepat');

      // 4. Filter signs by dialect & search
      final filteredJakarta = await dbService.querySigns(dialek: 'Jakarta');
      expect(filteredJakarta.length, 2); // 'sign_halo_jkt' + 'Semua BISINDO'

      final searchA = await dbService.querySigns(searchQuery: 'kepalan');
      expect(searchA.length, 1);
      expect(searchA.first['id'], 'sign_a');

      // 5. Delete (Hapus simpanan / Unbookmark)
      await dbService.deleteSavedSign('u_test', 'sign_a');
      final afterDelete = await dbService.getSavedSigns('u_test');
      expect(afterDelete.isEmpty, isTrue);
    });

    test('4. Lesson Progress & Persentase Penguasaan Modul', () async {
      // Catat progres beberapa modul
      await dbService.saveLessonProgress(
        userId: 'u_test',
        lessonId: 'lesson_abjad_1',
        isCompleted: true,
        lastSignIndex: 5,
      );
      await dbService.saveLessonProgress(
        userId: 'u_test',
        lessonId: 'lesson_harian_1',
        isCompleted: true,
        lastSignIndex: 5,
      );
      await dbService.saveLessonProgress(
        userId: 'u_test',
        lessonId: 'lesson_tuli_1',
        isCompleted: true,
        lastSignIndex: 5,
      );

      final progressMap = await dbService.getLessonProgressMap('u_test');
      expect(progressMap['lesson_abjad_1']!['isCompleted'], isTrue);
      expect(progressMap['lesson_harian_1']!['isCompleted'], isTrue);

      final mastery = await dbService.getModuleMasteryStats('u_test');
      expect(mastery['bisindoMasteryPercentage'], greaterThanOrEqualTo(50));
      expect(mastery['fingerAlphabetPercentage'], greaterThanOrEqualTo(60));
      expect(mastery['dailySignPercentage'], greaterThanOrEqualTo(50));
      expect(mastery['deafConversationPercentage'], greaterThanOrEqualTo(50));
    });

    test('5. Target Harian, Waktu Belajar, dan Perhitungan Streak', () async {
      final now = DateTime(2024, 1, 15);
      final res = await dbService.recordStudyTime(
        userId: 'u_test',
        durationSeconds: 1200, // 20 menit
        xpEarned: 100,
        targetMinutes: 20,
        customDate: now,
      );

      expect(res['targetMet'], isTrue);
      expect(res['currentStreak'], greaterThanOrEqualTo(1));

      final weeklyStats = await dbService.getWeeklyStudyStats('u_test', customNow: now);
      expect(weeklyStats['weeklyStudyDuration'], contains('20m'));
      expect(weeklyStats['dailyTargetMet'], isTrue);

      final streakData = await dbService.getUserStreak('u_test');
      expect(streakData['currentStreak'], greaterThanOrEqualTo(1));
    });

    test('6. Formula Deterministik XP, Leveling, Tier, dan Gelar Kehormatan', () async {
      // Deterministic formulas:
      // Level = 1 + floor(xp / 100) — sama dengan fungsi
      // hitung_level_dari_xp di database Supabase.
      expect(DatabaseService.calculateLevel(0), 1);
      expect(DatabaseService.calculateLevel(99), 1);
      expect(DatabaseService.calculateLevel(100), 2);
      expect(DatabaseService.calculateLevel(4850), 49);

      // Tiers & Honor Titles:
      // Level 1-4: Tier I
      expect(DatabaseService.calculateTierAndTitle(1)['tier'], 'Tier I');
      expect(DatabaseService.calculateTierAndTitle(1)['honorTitle'], 'Penjelajah Isyarat Pemula');

      // Level 5-9: Tier II
      expect(DatabaseService.calculateTierAndTitle(5)['tier'], 'Tier II');
      expect(DatabaseService.calculateTierAndTitle(5)['honorTitle'], 'Pembelajar Isyarat Gigih');

      // Level 10-15: Tier III
      expect(DatabaseService.calculateTierAndTitle(14)['tier'], 'Tier III');
      expect(DatabaseService.calculateTierAndTitle(14)['honorTitle'], 'Pejuang Isyarat Tangguh');

      // Level 16-20: Tier IV
      expect(DatabaseService.calculateTierAndTitle(18)['tier'], 'Tier IV');
      expect(DatabaseService.calculateTierAndTitle(18)['honorTitle'], 'Ahli Isyarat Terampil');

      // Level 21+: Tier V
      expect(DatabaseService.calculateTierAndTitle(21)['tier'], 'Tier V');
      expect(DatabaseService.calculateTierAndTitle(21)['honorTitle'], 'Mahaguru Isyarat Nusantara');

      // DB addXp
      final xpResult = await dbService.addXp('u_test', 1000, currentXp: 4850);
      expect(xpResult['totalXp'], 5850);
      expect(xpResult['level'], 59); // 1 + floor(5850 / 100) = 59
      expect(xpResult['tier'], 'Tier V');
      expect(xpResult['honorTitle'], 'Mahaguru Isyarat Nusantara');
    });

    test('7. Riwayat Latihan Kamera, Akurasi, dan Presisi Gestur', () async {
      // Seed 5 latihan awal
      await dbService.seedInitialPracticeHistoryIfEmpty('u_test');

      // Catat 2 sesi baru dengan akurasi 96% dan 98%
      await dbService.recordPracticeHistory(
        userId: 'u_test',
        tipe: 'camera_gesture',
        signId: 'sign_b',
        akurasi: 0.96,
        statusSukses: true,
        xpEarned: 30,
      );
      await dbService.recordPracticeHistory(
        userId: 'u_test',
        tipe: 'camera_gesture',
        signId: 'sign_c',
        akurasi: 0.98,
        statusSukses: true,
        xpEarned: 30,
      );

      final stats = await dbService.getPracticeAccuracyStats('u_test');
      expect(stats['cameraAccuracy'], greaterThanOrEqualTo(90.0));
      expect(stats['movementAccuracyPercentage'], greaterThanOrEqualTo(90));
    });

    test('8. Katalog 12 Lencana Prestasi, Visibilitas Toggle, & Unlock', () async {
      // Inisialisasi katalog 12 lencana (sama dengan tabel badges
      // di database Supabase). Semua terkunci di awal.
      await dbService.seedBadgesIfEmpty('u_test');

      final badges = await dbService.getUserBadges('u_test');
      expect(badges.length, 12);

      // Verifikasi status default: tidak ada lencana yang dibuka
      final displayedBadges = badges.where((b) => b['is_displayed'] == 1 && b['is_unlocked'] == 1).toList();
      expect(displayedBadges.length, 0);

      // Toggle tampilkan 'langkah-perdana'
      await dbService.toggleBadgeVisibility('u_test', 'langkah-perdana', true);
      final afterToggle = await dbService.getUserBadges('u_test');
      final b1 = afterToggle.firstWhere((b) => b['badge_id'] == 'langkah-perdana');
      expect(b1['is_displayed'], 1);

      // Unlock 'bookmark-pertama' (Bookmark Pertama)
      await dbService.unlockBadge('u_test', 'bookmark-pertama');
      final afterUnlock = await dbService.getUserBadges('u_test');
      final b6 = afterUnlock.firstWhere((b) => b['badge_id'] == 'bookmark-pertama');
      expect(b6['is_unlocked'], 1);
      expect(b6['is_displayed'], 1);
      expect(b6['unlocked_at'], isNotNull);
    });

    test('9. Full Sync: migrateFromLocalStorage menyinkronkan seluruh entitas', () async {
      // Jalankan migrasi penuh dari local storage
      await dbService.migrateFromLocalStorage(storage);

      // 1. User
      final user = await userRepo.getUserById('u_test');
      expect(user, isNotNull);
      expect(user!.nama, 'Budi Santoso');

      // 2. Saved signs
      final saved = await dbService.getSavedSigns('u_test');
      expect(saved.length, greaterThanOrEqualTo(2));

      // 3. Lesson progress
      final progress = await dbService.getLessonProgressMap('u_test');
      expect(progress.containsKey('l1'), isTrue);
      expect(progress.containsKey('l2'), isTrue);

      // 4. Badges
      final badges = await dbService.getUserBadges('u_test');
      expect(badges.length, 12);

      // 5. ProfileViewModel integrasi penuh
      final profileVm = ProfileViewModel(
        authRepository: authRepo,
        storageService: storage,
        userRepository: userRepo,
        lessonRepository: lessonRepo,
        dictionaryRepository: dictRepo,
      );
      await profileVm.refreshStats();

      expect(profileVm.displayName, 'Budi Santoso');
      expect(profileVm.stats.allBadges.length, 12);
      expect(profileVm.stats.badges.length, 0);
      // Akun baru mulai XP 0, level 1, streak 0 (bukan 4850 / 18).
      expect(profileVm.stats.totalXp, 0);
      expect(profileVm.stats.level, 1);
      expect(profileVm.stats.streakDays, 0);
    });
  });
}
