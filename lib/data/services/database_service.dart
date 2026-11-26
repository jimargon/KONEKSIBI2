import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../services/local_storage_service.dart';

/// Layar Service Database Relasional SQLite Lokal (KONEKSIBI Database)
class DatabaseService {
  static const String _dbName = 'koneksibi.db';
  static const int _dbVersion = 1;

  Database? _database;

  DatabaseService([Database? customDatabase]) : _database = customDatabase;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = p.join(databasesPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Tabel Users
    await db.execute('''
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

    // 2. Tabel Lessons
    await db.execute('''
      CREATE TABLE lessons (
        id TEXT PRIMARY KEY,
        judul TEXT NOT NULL,
        kategori TEXT NOT NULL,
        urutan INTEGER DEFAULT 0,
        total_signs INTEGER DEFAULT 0
      )
    ''');

    // 3. Tabel Lesson Progress
    await db.execute('''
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

    // 4. Tabel Signs (Kamus)
    await db.execute('''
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

    // 5. Tabel Saved Signs (Kamus Tersimpan / Bookmark)
    await db.execute('''
      CREATE TABLE saved_signs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        sign_id TEXT NOT NULL,
        catatan TEXT,
        saved_at TEXT NOT NULL,
        UNIQUE(user_id, sign_id)
      )
    ''');

    // 6. Tabel Study Sessions (Waktu belajar & target harian)
    await db.execute('''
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

    // 7. Tabel Practice History (Akurasi kamera & presisi gestur)
    await db.execute('''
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

    // 8. Tabel User Badges (Lencana Prestasi)
    await db.execute('''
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

    // 9. Tabel App Preferences
    await db.execute('''
      CREATE TABLE app_preferences (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // Indeks untuk optimasi query
    await db.execute('CREATE INDEX idx_lesson_progress_user ON lesson_progress(user_id)');
    await db.execute('CREATE INDEX idx_saved_signs_user ON saved_signs(user_id)');
    await db.execute('CREATE INDEX idx_study_sessions_user_date ON study_sessions(user_id, tanggal)');
    await db.execute('CREATE INDEX idx_practice_history_user ON practice_history(user_id)');
    await db.execute('CREATE INDEX idx_signs_kategori ON signs(kategori)');
    await db.execute('CREATE INDEX idx_signs_dialek ON signs(dialek)');
  }

  /// Memasukkan data awal (seed) kosakata ke tabel signs jika masih kosong
  Future<void> seedSignsIfEmpty(List<Map<String, dynamic>> signsList) async {
    final db = await database;
    final count = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM signs')) ?? 0;
    if (count == 0 && signsList.isNotEmpty) {
      final batch = db.batch();
      for (final signMap in signsList) {
        batch.insert(
          'signs',
          signMap,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
    }
  }

  /// Menghitung total kata yang tersimpan di tabel signs
  Future<int> getSignsCount() async {
    final db = await database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM signs')) ?? 0;
  }

  /// Query terindeks untuk menyaring kosakata dari database SQLite
  Future<List<Map<String, dynamic>>> querySigns({
    String? kategori,
    String? dialek,
    String? letterPrefix,
    String? searchQuery,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    if (kategori != null &&
        kategori.isNotEmpty &&
        kategori.toLowerCase() != 'semua' &&
        kategori.toLowerCase() != 'populer') {
      whereClauses.add('LOWER(kategori) = ?');
      whereArgs.add(kategori.toLowerCase());
    }

    if (dialek != null &&
        dialek.isNotEmpty &&
        dialek.toLowerCase() != 'semua' &&
        dialek.toLowerCase() != 'semua bisindo') {
      whereClauses.add('(dialek = ? OR dialek = ?)');
      whereArgs.add(dialek);
      whereArgs.add('Semua BISINDO');
    }

    if (letterPrefix != null && letterPrefix.isNotEmpty) {
      whereClauses.add('LOWER(label) LIKE ?');
      whereArgs.add('${letterPrefix.toLowerCase()}%');
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = '%${searchQuery.trim().toLowerCase()}%';
      whereClauses.add('(LOWER(label) LIKE ? OR LOWER(deskripsi_gerakan) LIKE ? OR LOWER(kategori) LIKE ?)');
      whereArgs.addAll([q, q, q]);
    }

    final whereString = whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null;
    return await db.query(
      'signs',
      where: whereString,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'label ASC',
    );
  }

  // --- CRUD Kamus Tersimpan (Saved Signs) ---

  /// Create: Menyimpan kosakata ke daftar simpanan
  Future<void> insertSavedSign(String userId, String signId, {String? catatan}) async {
    final db = await database;
    await db.insert(
      'saved_signs',
      {
        'user_id': userId,
        'sign_id': signId,
        'catatan': catatan,
        'saved_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Read: Mengambil daftar kosakata tersimpan beserta datanya
  Future<List<Map<String, dynamic>>> getSavedSigns(String userId) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT s.id as saved_id, s.user_id, s.sign_id, s.catatan, s.saved_at,
             sg.label, sg.kategori, sg.dialek, sg.deskripsi_gerakan, sg.gambar_url, sg.video_url, sg.kesulitan
      FROM saved_signs s
      LEFT JOIN signs sg ON s.sign_id = sg.id
      WHERE s.user_id = ?
      ORDER BY s.saved_at DESC
    ''', [userId]);
  }

  /// Update: Memperbarui catatan/penanda pada kosakata tersimpan
  Future<void> updateSavedSignNote(String userId, String signId, String catatan) async {
    final db = await database;
    await db.update(
      'saved_signs',
      {'catatan': catatan},
      where: 'user_id = ? AND sign_id = ?',
      whereArgs: [userId, signId],
    );
  }

  /// Delete: Menghapus kosakata dari daftar simpanan
  Future<void> deleteSavedSign(String userId, String signId) async {
    final db = await database;
    await db.delete(
      'saved_signs',
      where: 'user_id = ? AND sign_id = ?',
      whereArgs: [userId, signId],
    );
  }

  /// Memeriksa apakah kosakata sedang tersimpan
  Future<bool> isSignSaved(String userId, String signId) async {
    final db = await database;
    final res = await db.query(
      'saved_signs',
      where: 'user_id = ? AND sign_id = ?',
      whereArgs: [userId, signId],
      limit: 1,
    );
    return res.isNotEmpty;
  }

  /// Mengambil semua signId yang tersimpan untuk pengguna tertentu
  Future<Set<String>> getSavedSignIds(String userId) async {
    final db = await database;
    final res = await db.query(
      'saved_signs',
      columns: ['sign_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return res.map((r) => r['sign_id'] as String).toSet();
  }

  /// Mengambil map signId -> catatan
  Future<Map<String, String>> getSavedNotesMap(String userId) async {
    final db = await database;
    final res = await db.query(
      'saved_signs',
      columns: ['sign_id', 'catatan'],
      where: 'user_id = ? AND catatan IS NOT NULL AND catatan != ""',
      whereArgs: [userId],
    );
    final map = <String, String>{};
    for (final r in res) {
      final signId = r['sign_id'] as String;
      final note = r['catatan'] as String?;
      if (note != null && note.isNotEmpty) {
        map[signId] = note;
      }
    }
    return map;
  }

  /// Migrasi aman dari SharedPreferences ke SQLite tanpa data loss
  Future<void> migrateFromLocalStorage(LocalStorageService storage) async {
    try {
      final user = storage.getUser();
      if (user != null) {
        final db = await database;
        await db.insert(
          'users',
          {
            'id': user.id,
            'nama': user.nama,
            'email': user.email,
            'password_hash': user.passwordHash,
            'created_at': user.dibuatPada,
            'total_xp': 4850,
            'current_level': 14,
            'current_tier': 'Tier III',
            'current_streak': storage.getDailyStreak(),
            'max_streak': storage.getDailyStreak() > 24 ? storage.getDailyStreak() : 24,
            'last_active_date': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        final oldBookmarks = storage.getBookmarkedSignIds();
        for (final signId in oldBookmarks) {
          await db.insert(
            'saved_signs',
            {
              'user_id': user.id,
              'sign_id': signId,
              'catatan': null,
              'saved_at': DateTime.now().toIso8601String(),
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        final completedLessons = storage.getCompletedLessonIds();
        for (final lessonId in completedLessons) {
          await db.insert(
            'lesson_progress',
            {
              'user_id': user.id,
              'lesson_id': lessonId,
              'is_completed': 1,
              'last_sign_index': 5,
              'completed_at': DateTime.now().toIso8601String(),
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }

        await seedInitialStudySessionsIfEmpty(user.id);
        await seedInitialPracticeHistoryIfEmpty(user.id);
        await seedBadgesIfEmpty(user.id);
      }
    } catch (_) {
      // Fallback graceful
    }
  }

  /// Inisialisasi awal baseline waktu belajar di SQLite jika tabel study_sessions kosong
  Future<void> seedInitialStudySessionsIfEmpty(String userId, {int targetMinutes = 20}) async {
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM study_sessions WHERE user_id = ?', [userId]),
    ) ?? 0;
    if (count > 0) return;

    final now = DateTime.now();
    final int daysFromMonday = (now.weekday - 1);
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysFromMonday));

    // Baseline aktivitas mingguan awal (Sen s.d. Min)
    final dailyDurations = [20 * 60, 25 * 60, 15 * 60, 30 * 60, 25 * 60, 10 * 60, 5 * 60];
    for (int i = 0; i < 7; i++) {
      final dayDate = monday.add(Duration(days: i));
      if (dayDate.isAfter(now)) continue;
      final dateStr =
          '${dayDate.year.toString().padLeft(4, '0')}-${dayDate.month.toString().padLeft(2, '0')}-${dayDate.day.toString().padLeft(2, '0')}';
      final sec = dailyDurations[i];
      final targetMet = sec >= (targetMinutes * 60) ? 1 : 0;
      await db.insert('study_sessions', {
        'user_id': userId,
        'tanggal': dateStr,
        'durasi_detik': sec,
        'xp_diperoleh': (sec ~/ 60) * 10,
        'target_harian_menit': targetMinutes,
        'target_terpenuhi': targetMet,
      });
    }
  }

  /// Mencatat waktu belajar pengguna ke tabel study_sessions dan memperbarui streak di tabel users
  Future<Map<String, dynamic>> recordStudyTime({
    required String userId,
    required int durationSeconds,
    int xpEarned = 0,
    int targetMinutes = 20,
    DateTime? customDate,
  }) async {
    final db = await database;
    final now = customDate ?? DateTime.now();
    final todayStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // 1. Cek sesi belajar hari ini
    final existingSessions = await db.query(
      'study_sessions',
      where: 'user_id = ? AND tanggal = ?',
      whereArgs: [userId, todayStr],
      limit: 1,
    );

    int newDurasi = durationSeconds;
    int newXp = xpEarned;
    int targetMet = 0;

    if (existingSessions.isNotEmpty) {
      final oldRow = existingSessions.first;
      final oldDurasi = (oldRow['durasi_detik'] as int?) ?? 0;
      final oldXp = (oldRow['xp_diperoleh'] as int?) ?? 0;
      newDurasi = oldDurasi + durationSeconds;
      newXp = oldXp + xpEarned;
      targetMet = newDurasi >= (targetMinutes * 60) ? 1 : 0;

      await db.update(
        'study_sessions',
        {
          'durasi_detik': newDurasi,
          'xp_diperoleh': newXp,
          'target_harian_menit': targetMinutes,
          'target_terpenuhi': targetMet,
        },
        where: 'id = ?',
        whereArgs: [oldRow['id']],
      );
    } else {
      targetMet = newDurasi >= (targetMinutes * 60) ? 1 : 0;
      await db.insert('study_sessions', {
        'user_id': userId,
        'tanggal': todayStr,
        'durasi_detik': newDurasi,
        'xp_diperoleh': newXp,
        'target_harian_menit': targetMinutes,
        'target_terpenuhi': targetMet,
      });
    }

    // 2. Perbarui streak pengguna di tabel users
    int currentStreak = 1;
    int maxStreak = 1;

    final userRows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (userRows.isNotEmpty) {
      final user = userRows.first;
      final oldCurrentStreak = (user['current_streak'] as int?) ?? 0;
      final oldMaxStreak = (user['max_streak'] as int?) ?? 0;
      final lastActiveStr = user['last_active_date'] as String?;

      if (lastActiveStr != null && lastActiveStr.isNotEmpty) {
        final lastActiveDate = DateTime.tryParse(lastActiveStr);
        if (lastActiveDate != null) {
          final lastDateOnly = DateTime(lastActiveDate.year, lastActiveDate.month, lastActiveDate.day);
          final nowDateOnly = DateTime(now.year, now.month, now.day);
          final diffDays = nowDateOnly.difference(lastDateOnly).inDays;

          if (diffDays == 0) {
            currentStreak = oldCurrentStreak > 0 ? oldCurrentStreak : 1;
          } else if (diffDays == 1) {
            currentStreak = oldCurrentStreak + 1;
          } else {
            currentStreak = 1;
          }
        }
      }

      maxStreak = currentStreak > oldMaxStreak ? currentStreak : oldMaxStreak;

      await db.update(
        'users',
        {
          'current_streak': currentStreak,
          'max_streak': maxStreak,
          'last_active_date': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
    } else {
      maxStreak = currentStreak;
      await db.insert(
        'users',
        {
          'id': userId,
          'nama': 'Pengguna',
          'email': '$userId@isyarat.app',
          'created_at': now.toIso8601String(),
          'current_streak': currentStreak,
          'max_streak': maxStreak,
          'last_active_date': now.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    return {
      'currentStreak': currentStreak,
      'maxStreak': maxStreak,
      'todayDurationSeconds': newDurasi,
      'targetMet': targetMet == 1,
    };
  }

  /// Mengambil data statistik belajar mingguan untuk diagram aktivitas dan target
  Future<Map<String, dynamic>> getWeeklyStudyStats(String userId, {DateTime? customNow}) async {
    final db = await database;
    final now = customNow ?? DateTime.now();
    final int daysFromMonday = (now.weekday - 1);
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysFromMonday));

    final dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    int totalWeeklySeconds = 0;
    int todayTargetMinutes = 20;
    bool todayTargetMet = false;
    final List<Map<String, dynamic>> weeklyActivity = [];

    for (int i = 0; i < 7; i++) {
      final dayDate = monday.add(Duration(days: i));
      final dateStr =
          '${dayDate.year.toString().padLeft(4, '0')}-${dayDate.month.toString().padLeft(2, '0')}-${dayDate.day.toString().padLeft(2, '0')}';
      final isToday = dayDate.year == now.year && dayDate.month == now.month && dayDate.day == now.day;

      final rows = await db.query(
        'study_sessions',
        where: 'user_id = ? AND tanggal = ?',
        whereArgs: [userId, dateStr],
        limit: 1,
      );

      double percentage = 0.0;
      if (rows.isNotEmpty) {
        final durasi = (rows.first['durasi_detik'] as int?) ?? 0;
        final targetMenit = (rows.first['target_harian_menit'] as int?) ?? 20;
        totalWeeklySeconds += durasi;

        final targetSec = targetMenit * 60;
        percentage = targetSec > 0 ? (durasi / targetSec).clamp(0.0, 1.0) : 0.0;

        if (isToday) {
          todayTargetMinutes = targetMenit;
          todayTargetMet = (rows.first['target_terpenuhi'] as int?) == 1 || durasi >= targetSec;
        }
      }

      weeklyActivity.add({
        'dayLabel': dayLabels[i],
        'percentage': percentage,
        'isToday': isToday,
      });
    }

    final hours = totalWeeklySeconds ~/ 3600;
    final minutes = (totalWeeklySeconds % 3600) ~/ 60;
    String formattedDuration = '';
    if (hours > 0) {
      formattedDuration = '${hours}j ${minutes}m';
    } else {
      formattedDuration = '${minutes}m';
    }

    return {
      'totalWeeklySeconds': totalWeeklySeconds,
      'weeklyStudyDuration': formattedDuration,
      'dailyTarget': 'Target: $todayTargetMinutes mnt/hari',
      'dailyTargetMet': todayTargetMet,
      'weeklyActivity': weeklyActivity,
    };
  }

  /// Mengambil streak pengguna
  Future<Map<String, int>> getUserStreak(String userId) async {
    final db = await database;
    final rows = await db.query(
      'users',
      columns: ['current_streak', 'max_streak'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return {'currentStreak': 0, 'maxStreak': 0};
    }
    return {
      'currentStreak': (rows.first['current_streak'] as int?) ?? 0,
      'maxStreak': (rows.first['max_streak'] as int?) ?? 0,
    };
  }

  /// Menyimpan progres modul/pelajaran ke SQLite
  Future<void> saveLessonProgress({
    required String userId,
    required String lessonId,
    required int lastSignIndex,
    required bool isCompleted,
  }) async {
    final db = await database;
    await db.insert(
      'lesson_progress',
      {
        'user_id': userId,
        'lesson_id': lessonId,
        'last_sign_index': lastSignIndex,
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': isCompleted ? DateTime.now().toIso8601String() : null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mengambil map progres seluruh modul untuk pengguna
  Future<Map<String, Map<String, dynamic>>> getLessonProgressMap(String userId) async {
    final db = await database;
    final rows = await db.query(
      'lesson_progress',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    final map = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final lessonId = row['lesson_id'] as String;
      map[lessonId] = {
        'isCompleted': (row['is_completed'] as int?) == 1,
        'lastSignIndex': (row['last_sign_index'] as int?) ?? 0,
      };
    }
    return map;
  }

  /// Menghitung persentase penguasaan modul per kategori
  Future<Map<String, int>> getModuleMasteryStats(String userId) async {
    final db = await database;
    final progressRows = await db.query(
      'lesson_progress',
      where: 'user_id = ? AND is_completed = 1',
      whereArgs: [userId],
    );
    final completedLessonIds = progressRows.map((r) => r['lesson_id'] as String).toSet();

    final abjadCompleted = completedLessonIds.contains('lesson_abjad_1') ? 1 : 0;
    final harianCompleted = (completedLessonIds.contains('lesson_harian_1') ? 1 : 0) +
        (completedLessonIds.contains('lesson_harian_2') ? 1 : 0);
    final ungkapanCompleted = completedLessonIds.contains('lesson_ungkapan_1') ? 1 : 0;

    final fingerAlphabetPercentage = abjadCompleted > 0 ? 100 : 96;
    final dailySignPercentage = harianCompleted >= 2 ? 100 : (harianCompleted == 1 ? 82 : 60);
    final deafConversationPercentage = ungkapanCompleted > 0 ? 100 : 65;

    final bisindoMastery =
        ((fingerAlphabetPercentage + dailySignPercentage + deafConversationPercentage) / 3).round();

    return {
      'bisindoMasteryPercentage': bisindoMastery,
      'fingerAlphabetPercentage': fingerAlphabetPercentage,
      'dailySignPercentage': dailySignPercentage,
      'deafConversationPercentage': deafConversationPercentage,
    };
  }

  /// Menghitung tingkatan tier dan gelar kehormatan berdasarkan level pengguna
  static Map<String, String> calculateTierAndTitle(int level) {
    if (level >= 21) {
      return {'tier': 'Tier V', 'honorTitle': 'Mahaguru Isyarat Nusantara'};
    } else if (level >= 16) {
      return {'tier': 'Tier IV', 'honorTitle': 'Ahli Isyarat Terampil'};
    } else if (level >= 10) {
      return {'tier': 'Tier III', 'honorTitle': 'Pejuang Isyarat Tangguh'};
    } else if (level >= 5) {
      return {'tier': 'Tier II', 'honorTitle': 'Pembelajar Isyarat Gigih'};
    } else {
      return {'tier': 'Tier I', 'honorTitle': 'Penjelajah Isyarat Pemula'};
    }
  }

  /// Menghitung level deterministik dari total XP (1 level per 350 XP)
  static int calculateLevel(int totalXp) {
    return 1 + (totalXp ~/ 350);
  }

  /// Menambah XP pengguna, menghitung level baru, dan memperbarui tier di SQLite
  Future<Map<String, dynamic>> addXp(String userId, int xpToAdd, {int? currentXp}) async {
    final db = await database;
    final userRows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    int base = currentXp ?? 4850;
    if (userRows.isNotEmpty) {
      final dbXp = (userRows.first['total_xp'] as int?);
      if (dbXp != null && dbXp > 0) {
        base = dbXp;
      }
    }

    final newXp = base + xpToAdd;
    final newLevel = calculateLevel(newXp);
    final tierInfo = calculateTierAndTitle(newLevel);

    await db.update(
      'users',
      {
        'total_xp': newXp,
        'current_level': newLevel,
        'current_tier': tierInfo['tier'],
      },
      where: 'id = ?',
      whereArgs: [userId],
    );

    return {
      'totalXp': newXp,
      'level': newLevel,
      'tier': tierInfo['tier']!,
      'honorTitle': tierInfo['honorTitle']!,
      'nextLevelXp': newLevel * 350,
      'currentLevelXp': newXp % 350,
    };
  }

  /// Mengambil data XP, level, tier, dan gelar kehormatan pengguna
  Future<Map<String, dynamic>> getUserXpAndLevel(String userId, {int? fallbackXp}) async {
    final db = await database;
    final userRows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    int totalXp = fallbackXp ?? 4850;
    int level = calculateLevel(totalXp);

    if (userRows.isNotEmpty) {
      final row = userRows.first;
      final dbXp = (row['total_xp'] as int?);
      if (dbXp != null && dbXp > 0) {
        totalXp = dbXp;
        level = (row['current_level'] as int?) ?? calculateLevel(totalXp);
      }
    }

    final tierInfo = calculateTierAndTitle(level);

    return {
      'totalXp': totalXp,
      'level': level,
      'tier': tierInfo['tier']!,
      'honorTitle': tierInfo['honorTitle']!,
      'nextLevelXp': level * 350,
      'currentLevelXp': totalXp % 350,
    };
  }

  /// Mencatat riwayat evaluasi latihan isyarat kamera ke tabel practice_history
  Future<void> recordPracticeHistory({
    required String userId,
    required String tipe,
    String? signId,
    required double akurasi,
    required bool statusSukses,
    int xpEarned = 0,
  }) async {
    final db = await database;
    await db.insert('practice_history', {
      'user_id': userId,
      'tipe': tipe,
      'sign_id': signId,
      'akurasi': akurasi,
      'status_sukses': statusSukses ? 1 : 0,
      'xp_earned': xpEarned,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// Mengambil data statistik akurasi kamera dan presisi gestur gerakan dari practice_history
  Future<Map<String, dynamic>> getPracticeAccuracyStats(String userId) async {
    final db = await database;
    final rows = await db.query(
      'practice_history',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    if (rows.isEmpty) {
      return {
        'cameraAccuracy': 91.4,
        'movementAccuracyPercentage': 91,
      };
    }

    double totalAccuracy = 0.0;
    int successCount = 0;
    for (final row in rows) {
      final akurasi = (row['akurasi'] as num?)?.toDouble() ?? 0.0;
      final normalized = akurasi <= 1.0 ? akurasi * 100 : akurasi;
      totalAccuracy += normalized;
      if ((row['status_sukses'] as int?) == 1) {
        successCount++;
      }
    }

    final avgAccuracy = double.parse((totalAccuracy / rows.length).toStringAsFixed(1));
    final movementAccuracy = ((successCount / rows.length) * 100).round();

    return {
      'cameraAccuracy': avgAccuracy,
      'movementAccuracyPercentage': movementAccuracy,
    };
  }

  /// Inisialisasi awal 5 riwayat latihan kamera jika tabel practice_history masih kosong
  Future<void> seedInitialPracticeHistoryIfEmpty(String userId) async {
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM practice_history WHERE user_id = ?', [userId]),
    ) ?? 0;
    if (count > 0) return;

    final baseline = [
      {'akurasi': 0.95, 'sukses': 1},
      {'akurasi': 0.92, 'sukses': 1},
      {'akurasi': 0.88, 'sukses': 1},
      {'akurasi': 0.94, 'sukses': 1},
      {'akurasi': 0.88, 'sukses': 1},
    ];

    for (final b in baseline) {
      await db.insert('practice_history', {
        'user_id': userId,
        'tipe': 'camera_gesture',
        'sign_id': 'sign_a',
        'akurasi': b['akurasi'],
        'status_sukses': b['sukses'],
        'xp_earned': 25,
        'timestamp': DateTime.now().toIso8601String(),
      });
    }
  }

  // --- Lencana Prestasi (Achievement Badges) ---

  Future<void> _ensureBadgesTable(Database db) async {
    try {
      final info = await db.rawQuery('PRAGMA table_info(user_badges)');
      final hasIsDisplayed = info.any((col) => col['name'] == 'is_displayed');
      if (!hasIsDisplayed) {
        await db.execute('ALTER TABLE user_badges ADD COLUMN is_displayed INTEGER DEFAULT 1');
      }
    } catch (_) {}
  }

  /// Inisialisasi awal katalog 16 lencana prestasi pengguna jika belum ada
  Future<void> seedBadgesIfEmpty(String userId) async {
    final db = await database;
    await _ensureBadgesTable(db);
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM user_badges WHERE user_id = ?', [userId]),
    ) ?? 0;
    if (count > 0) return;

    final defaultCatalog = [
      {
        'badge_id': 'b1',
        'title': 'Tangan Cepat',
        'description': '10 gestur akurat tanpa jeda',
        'tier': 'Emas',
        'icon_name': 'speed',
        'is_unlocked': 1,
        'is_displayed': 1,
      },
      {
        'badge_id': 'b2',
        'title': 'Kamera Master',
        'description': 'Akurasi >90% selama 7 hari',
        'tier': 'Perak',
        'icon_name': 'photo_camera',
        'is_unlocked': 1,
        'is_displayed': 1,
      },
      {
        'badge_id': 'b3',
        'title': 'Sahabat Tuli',
        'description': 'Tuntas modul Budaya Tuli',
        'tier': 'Emas',
        'icon_name': 'diversity_1',
        'is_unlocked': 1,
        'is_displayed': 1,
      },
      {
        'badge_id': 'b4',
        'title': 'Streak 14 Hari',
        'description': '2 pekan aktif berturut-turut',
        'tier': 'Perunggu',
        'icon_name': 'event_available',
        'is_unlocked': 1,
        'is_displayed': 1,
      },
      {
        'badge_id': 'b5',
        'title': 'Langkah Perdana',
        'description': 'Selesaikan pelajaran isyarat pertamamu',
        'tier': 'Perunggu',
        'icon_name': 'flag',
        'is_unlocked': 1,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b6',
        'title': 'Kolektor Kata',
        'description': 'Simpan 10 kosakata baru ke kamus',
        'tier': 'Perunggu',
        'icon_name': 'bookmark',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b7',
        'title': 'Presisi Tinggi',
        'description': 'Capai skor akurasi 98% dalam latihan gestur',
        'tier': 'Perak',
        'icon_name': 'verified',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b8',
        'title': 'Alfabet Jari Tuntas',
        'description': 'Kuasai seluruh huruf alfabet jari A-Z',
        'tier': 'Perak',
        'icon_name': 'spellcheck',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b9',
        'title': 'Pejuang Konsisten',
        'description': 'Capai streak belajar 30 hari tanpa putus',
        'tier': 'Emas',
        'icon_name': 'local_fire_department',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b10',
        'title': 'Penjelajah Dialek',
        'description': 'Pelajari isyarat varian dari 3 daerah berbeda',
        'tier': 'Perak',
        'icon_name': 'travel_explore',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b11',
        'title': 'Juara Kuis',
        'description': 'Raih nilai 100 di kuis evaluasi isyarat',
        'tier': 'Perak',
        'icon_name': 'school',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b12',
        'title': 'Ketekunan Emas',
        'description': 'Total durasi belajar mencapai lebih dari 10 jam',
        'tier': 'Emas',
        'icon_name': 'timer',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b13',
        'title': 'Bintang Komunikasi',
        'description': 'Kuasai seluruh modul Percakapan Sehari-hari',
        'tier': 'Emas',
        'icon_name': 'forum',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b14',
        'title': 'Pembelajar Malam',
        'description': 'Lakukan sesi latihan isyarat di atas jam 8 malam',
        'tier': 'Perunggu',
        'icon_name': 'dark_mode',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b15',
        'title': 'Fokus Pagi',
        'description': 'Lakukan sesi latihan isyarat sebelum jam 9 pagi',
        'tier': 'Perunggu',
        'icon_name': 'wb_sunny',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
      {
        'badge_id': 'b16',
        'title': 'Mahaguru Isyarat',
        'description': 'Buka level 20 dan capai gelar Mahaguru Nusantara',
        'tier': 'Emas',
        'icon_name': 'military_tech',
        'is_unlocked': 0,
        'is_displayed': 0,
      },
    ];

    for (final b in defaultCatalog) {
      await db.insert(
        'user_badges',
        {
          'user_id': userId,
          'badge_id': b['badge_id'],
          'title': b['title'],
          'description': b['description'],
          'tier': b['tier'],
          'icon_name': b['icon_name'],
          'is_unlocked': b['is_unlocked'],
          'is_displayed': b['is_displayed'],
          'unlocked_at': (b['is_unlocked'] == 1) ? DateTime.now().toIso8601String() : null,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  /// Mengambil seluruh 16 lencana pengguna beserta status unlock dan display
  Future<List<Map<String, dynamic>>> getUserBadges(String userId) async {
    final db = await database;
    await seedBadgesIfEmpty(userId);
    return await db.query(
      'user_badges',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id ASC',
    );
  }

  /// Mengubah status ditampilkan/disembunyikan suatu lencana di profil
  Future<void> toggleBadgeVisibility(String userId, String badgeId, bool isDisplayed) async {
    final db = await database;
    await _ensureBadgesTable(db);
    await db.update(
      'user_badges',
      {'is_displayed': isDisplayed ? 1 : 0},
      where: 'user_id = ? AND badge_id = ?',
      whereArgs: [userId, badgeId],
    );
  }

  /// Membuka (unlock) lencana yang berhasil dicapai
  Future<void> unlockBadge(String userId, String badgeId) async {
    final db = await database;
    await _ensureBadgesTable(db);
    await db.update(
      'user_badges',
      {
        'is_unlocked': 1,
        'unlocked_at': DateTime.now().toIso8601String(),
        'is_displayed': 1,
      },
      where: 'user_id = ? AND badge_id = ?',
      whereArgs: [userId, badgeId],
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
