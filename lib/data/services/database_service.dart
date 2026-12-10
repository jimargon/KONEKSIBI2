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
        created_at TEXT NOT NULL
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

    // 6. Tabel Practice History (Akurasi kamera & presisi gestur)
    await db.execute('''
      CREATE TABLE practice_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL,
        tipe TEXT NOT NULL,
        sign_id TEXT,
        akurasi REAL DEFAULT 0.0,
        status_sukses INTEGER DEFAULT 1,
        timestamp TEXT NOT NULL
      )
    ''');

    // 7. Tabel App Preferences
    await db.execute('''
      CREATE TABLE app_preferences (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // Indeks untuk optimasi query
    await db.execute('CREATE INDEX idx_lesson_progress_user ON lesson_progress(user_id)');
    await db.execute('CREATE INDEX idx_saved_signs_user ON saved_signs(user_id)');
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

      }
    } catch (_) {
      // Fallback graceful
    }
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

  /// Mencatat riwayat evaluasi latihan isyarat kamera ke tabel practice_history
  Future<void> recordPracticeHistory({
    required String userId,
    required String tipe,
    String? signId,
    required double akurasi,
    required bool statusSukses,
  }) async {
    final db = await database;
    await db.insert('practice_history', {
      'user_id': userId,
      'tipe': tipe,
      'sign_id': signId,
      'akurasi': akurasi,
      'status_sukses': statusSukses ? 1 : 0,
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
      // Akun baru belum pernah latihan: akurasinya 0, bukan 91.4%.
      // Nilai lama (91.4% / 91%) adalah angka contoh, bukan hasil nyata.
      return {
        'cameraAccuracy': 0.0,
        'movementAccuracyPercentage': 0,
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

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
