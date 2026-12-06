import 'package:sqflite/sqflite.dart';
import '../../domain/models/user.dart';
import '../services/database_service.dart';

/// Repository untuk mengelola persistensi data pengguna di SQLite
class UserRepository {
  final DatabaseService databaseService;

  UserRepository({required this.databaseService});

  Future<void> saveUser(User user) async {
    final db = await databaseService.database;
    await db.insert(
      'users',
      {
        'id': user.id,
        'nama': user.nama,
        'email': user.email,
        'password_hash': user.passwordHash,
        'created_at': user.dibuatPada.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<User?> getUserById(String id) async {
    final db = await databaseService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    final row = maps.first;
    return User(
      id: row['id'] as String,
      nama: row['nama'] as String,
      email: row['email'] as String,
      passwordHash: row['password_hash'] as String? ?? '',
      dibuatPada: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Future<User?> getFirstUser() async {
    final db = await databaseService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    final row = maps.first;
    return User(
      id: row['id'] as String,
      nama: row['nama'] as String,
      email: row['email'] as String,
      passwordHash: row['password_hash'] as String? ?? '',
      dibuatPada: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Future<void> updateUser(User user) async {
    final db = await databaseService.database;
    await db.update(
      'users',
      {
        'nama': user.nama,
        'email': user.email,
        'password_hash': user.passwordHash,
        'created_at': user.dibuatPada.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  int _inMemoryStreak = 0;
  int _inMemoryMaxStreak = 0;
  int _inMemoryWeeklySeconds = 0;
  int _inMemoryTargetMinutes = DatabaseService.dailyTargetMinutes;
  bool _inMemoryTargetMet = false;

  /// Mencatat durasi belajar pengguna
  Future<Map<String, dynamic>> recordStudyTime({
    required String userId,
    required int durationSeconds,
    int xpEarned = 0,
    int targetMinutes = DatabaseService.dailyTargetMinutes,
    DateTime? customDate,
  }) async {
    try {
      final res = await databaseService.recordStudyTime(
        userId: userId,
        durationSeconds: durationSeconds,
        xpEarned: xpEarned,
        targetMinutes: targetMinutes,
        customDate: customDate,
      );
      _inMemoryStreak = res['currentStreak'] as int;
      _inMemoryMaxStreak = res['maxStreak'] as int;
      _inMemoryWeeklySeconds += durationSeconds;
      _inMemoryTargetMinutes = targetMinutes;
      _inMemoryTargetMet = res['targetMet'] as bool;
      return res;
    } catch (_) {
      _inMemoryWeeklySeconds += durationSeconds;
      _inMemoryTargetMet = (_inMemoryWeeklySeconds >= _inMemoryTargetMinutes * 60);
      return {
        'currentStreak': _inMemoryStreak,
        'maxStreak': _inMemoryMaxStreak,
        'todayDurationSeconds': durationSeconds,
        'targetMet': _inMemoryTargetMet,
      };
    }
  }

  /// Mengambil statistik waktu belajar mingguan dan target harian
  Future<Map<String, dynamic>> getWeeklyStudyStats(String userId, {DateTime? customNow}) async {
    try {
      return await databaseService.getWeeklyStudyStats(userId, customNow: customNow);
    } catch (_) {
      final hours = _inMemoryWeeklySeconds ~/ 3600;
      final minutes = (_inMemoryWeeklySeconds % 3600) ~/ 60;
      return {
        'totalWeeklySeconds': _inMemoryWeeklySeconds,
        'weeklyStudyDuration': hours > 0 ? '${hours}j ${minutes}m' : '${minutes}m',
        'dailyTarget': 'Target: $_inMemoryTargetMinutes mnt/hari',
        'dailyTargetMet': _inMemoryTargetMet,
        'weeklyActivity': const [
          {'dayLabel': 'Sen', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Sel', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Rab', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Kam', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Jum', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Sab', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
          {'dayLabel': 'Min', 'percentage': 0.0, 'isToday': false, 'durationSeconds': 0},
        ],
      };
    }
  }

  /// Mengambil streak pengguna
  Future<Map<String, int>> getUserStreak(String userId) async {
    try {
      final res = await databaseService.getUserStreak(userId);
      if (res['currentStreak'] != null && res['currentStreak']! > 0) {
        return res;
      }
      return {'currentStreak': _inMemoryStreak, 'maxStreak': _inMemoryMaxStreak};
    } catch (_) {
      return {'currentStreak': _inMemoryStreak, 'maxStreak': _inMemoryMaxStreak};
    }
  }

  int _inMemoryTotalXp = 0;
  int _inMemoryLevel = 1;
  double _inMemoryCameraAccuracy = 0.0;
  int _inMemoryMovementAccuracy = 0;

  /// Mencatat riwayat latihan isyarat kamera
  Future<void> recordPracticeHistory({
    required String userId,
    required String tipe,
    String? signId,
    required double akurasi,
    required bool statusSukses,
    int xpEarned = 0,
  }) async {
    try {
      await databaseService.recordPracticeHistory(
        userId: userId,
        tipe: tipe,
        signId: signId,
        akurasi: akurasi,
        statusSukses: statusSukses,
        xpEarned: xpEarned,
      );
      final stats = await databaseService.getPracticeAccuracyStats(userId);
      _inMemoryCameraAccuracy = (stats['cameraAccuracy'] as num).toDouble();
      _inMemoryMovementAccuracy = stats['movementAccuracyPercentage'] as int;
    } catch (_) {
      final normalized = akurasi <= 1.0 ? akurasi * 100 : akurasi;
      _inMemoryCameraAccuracy =
          double.parse(((_inMemoryCameraAccuracy + normalized) / 2).toStringAsFixed(1));
    }
  }

  /// Mengambil data statistik akurasi kamera dan presisi gestur
  Future<Map<String, dynamic>> getPracticeAccuracyStats(String userId) async {
    try {
      return await databaseService.getPracticeAccuracyStats(userId);
    } catch (_) {
      return {
        'cameraAccuracy': _inMemoryCameraAccuracy,
        'movementAccuracyPercentage': _inMemoryMovementAccuracy,
      };
    }
  }

  /// Menambah XP pengguna dan mengkalkulasi level baru
  Future<Map<String, dynamic>> addXp(String userId, int xpToAdd, {int? currentXp}) async {
    try {
      final res = await databaseService.addXp(userId, xpToAdd, currentXp: currentXp);
      _inMemoryTotalXp = res['totalXp'] as int;
      _inMemoryLevel = res['level'] as int;
      return res;
    } catch (_) {
      if (currentXp != null && _inMemoryTotalXp == 0) {
        _inMemoryTotalXp = currentXp;
      }
      _inMemoryTotalXp += xpToAdd;
      _inMemoryLevel = DatabaseService.calculateLevel(_inMemoryTotalXp);
      final tierInfo = DatabaseService.calculateTierAndTitle(_inMemoryLevel);
      return {
        'totalXp': _inMemoryTotalXp,
        'level': _inMemoryLevel,
        'tier': tierInfo['tier']!,
        'honorTitle': tierInfo['honorTitle']!,
        'nextLevelXp': _inMemoryLevel * 100,
        'currentLevelXp': _inMemoryTotalXp % 100,
      };
    }
  }

  // Katalog lencana — sama dengan tabel badges di database Supabase.
  // Semua terkunci di awal; lencana dibuka lewat database, bukan dari sini.
  List<Map<String, dynamic>> _inMemoryBadges = [
    {'badge_id': 'langkah-perdana', 'title': 'Langkah Perdana', 'description': 'Daftar pertama kali dan selesaikan pelajaran pertama.', 'tier': 'Perunggu', 'icon_name': 'star', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'pelajar-abjad', 'title': 'Pelajar Abjad', 'description': 'Selesaikan modul Abjad BISINDO Dasar (A - Z).', 'tier': 'Perunggu', 'icon_name': 'book', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'pelajar-angka', 'title': 'Pelajar Angka', 'description': 'Selesaikan modul Angka Dasar (0 - 9).', 'tier': 'Perunggu', 'icon_name': 'book', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'penyapa-ramah', 'title': 'Penyapa Ramah', 'description': 'Selesaikan modul Sapaan & Ungkapan Sehari-hari.', 'tier': 'Perunggu', 'icon_name': 'smile', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'modul-pertama', 'title': 'Modul Pertama Selesai', 'description': 'Selesaikan satu modul pertama kali (modul mana saja).', 'tier': 'Perunggu', 'icon_name': 'flag', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'kuis-pertama', 'title': 'Kuis Pertama', 'description': 'Selesaikan satu kuis pertama kali, walaupun ada jawaban yang salah.', 'tier': 'Perunggu', 'icon_name': 'check', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'kuis-sempurna', 'title': 'Kuis Sempurna', 'description': 'Dapatkan 5 dari 5 jawaban benar dalam satu kuis, pertama kali.', 'tier': 'Perunggu', 'icon_name': 'trophy', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'penerjemah-pertama', 'title': 'Penerjemah Pertama', 'description': 'Pakai Penerjemah pertama kali (satu terjemahan selesai).', 'tier': 'Perunggu', 'icon_name': 'translate', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'bookmark-pertama', 'title': 'Bookmark Pertama', 'description': 'Simpan satu isyarat pertama kali ke bookmark.', 'tier': 'Perunggu', 'icon_name': 'bookmark', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'streak-7', 'title': 'Streak 7 Hari', 'description': 'Belajar 7 hari berturut-turut.', 'tier': 'Perunggu', 'icon_name': 'flame', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'streak-14', 'title': 'Streak 14 Hari', 'description': 'Belajar 14 hari berturut-turut.', 'tier': 'Perunggu', 'icon_name': 'flame', 'is_unlocked': 0, 'is_displayed': 0},
    {'badge_id': 'streak-30', 'title': 'Streak 30 Hari', 'description': 'Belajar 30 hari berturut-turut.', 'tier': 'Perunggu', 'icon_name': 'flame', 'is_unlocked': 0, 'is_displayed': 0},
  ];

  /// Mengambil daftar lencana prestasi pengguna
  Future<List<Map<String, dynamic>>> getUserBadges(String userId) async {
    try {
      final res = await databaseService.getUserBadges(userId);
      if (res.isNotEmpty) return res;
      return _inMemoryBadges;
    } catch (_) {
      return _inMemoryBadges;
    }
  }

  /// Mengubah status visibilitas lencana untuk ditampilkan di profil
  Future<void> toggleBadgeVisibility(String userId, String badgeId, bool isDisplayed) async {
    try {
      await databaseService.toggleBadgeVisibility(userId, badgeId, isDisplayed);
    } catch (_) {}

    _inMemoryBadges = _inMemoryBadges.map((b) {
      if (b['badge_id'] == badgeId) {
        final copy = Map<String, dynamic>.from(b);
        copy['is_displayed'] = isDisplayed ? 1 : 0;
        return copy;
      }
      return b;
    }).toList();
  }

  /// Membuka (unlock) lencana
  Future<void> unlockBadge(String userId, String badgeId) async {
    try {
      await databaseService.unlockBadge(userId, badgeId);
    } catch (_) {}

    _inMemoryBadges = _inMemoryBadges.map((b) {
      if (b['badge_id'] == badgeId) {
        final copy = Map<String, dynamic>.from(b);
        copy['is_unlocked'] = 1;
        copy['is_displayed'] = 1;
        copy['unlocked_at'] = DateTime.now().toIso8601String();
        return copy;
      }
      return b;
    }).toList();
  }

  /// Mengambil data XP, level, tier, dan gelar kehormatan
  Future<Map<String, dynamic>> getUserXpAndLevel(String userId, {int? fallbackXp}) async {
    try {
      final res = await databaseService.getUserXpAndLevel(userId, fallbackXp: fallbackXp);
      _inMemoryTotalXp = res['totalXp'] as int;
      _inMemoryLevel = res['level'] as int;
      return res;
    } catch (_) {
      if (fallbackXp != null && _inMemoryTotalXp == 0) {
        _inMemoryTotalXp = fallbackXp;
        _inMemoryLevel = DatabaseService.calculateLevel(fallbackXp);
      }
      final tierInfo = DatabaseService.calculateTierAndTitle(_inMemoryLevel);
      return {
        'totalXp': _inMemoryTotalXp,
        'level': _inMemoryLevel,
        'tier': tierInfo['tier']!,
        'honorTitle': tierInfo['honorTitle']!,
        'nextLevelXp': _inMemoryLevel * 100,
        'currentLevelXp': _inMemoryTotalXp % 100,
      };
    }
  }
}
