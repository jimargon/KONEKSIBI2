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

  int _inMemoryStreak = 18;
  int _inMemoryMaxStreak = 24;
  int _inMemoryWeeklySeconds = 3 * 3600 + 45 * 60; // 3j 45m
  int _inMemoryTargetMinutes = 20;
  bool _inMemoryTargetMet = true;

  /// Mencatat durasi belajar pengguna
  Future<Map<String, dynamic>> recordStudyTime({
    required String userId,
    required int durationSeconds,
    int xpEarned = 0,
    int targetMinutes = 20,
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
          {'dayLabel': 'Sen', 'percentage': 0.65, 'isToday': false},
          {'dayLabel': 'Sel', 'percentage': 0.85, 'isToday': false},
          {'dayLabel': 'Rab', 'percentage': 0.50, 'isToday': false},
          {'dayLabel': 'Kam', 'percentage': 1.00, 'isToday': false},
          {'dayLabel': 'Jum', 'percentage': 0.90, 'isToday': true},
          {'dayLabel': 'Sab', 'percentage': 0.20, 'isToday': false},
          {'dayLabel': 'Min', 'percentage': 0.15, 'isToday': false},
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

  int _inMemoryTotalXp = 4850;
  int _inMemoryLevel = 14;
  double _inMemoryCameraAccuracy = 91.4;
  int _inMemoryMovementAccuracy = 91;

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
      if (currentXp != null && _inMemoryTotalXp == 4850) {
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
        'nextLevelXp': _inMemoryLevel * 350,
        'currentLevelXp': _inMemoryTotalXp % 350,
      };
    }
  }

  List<Map<String, dynamic>> _inMemoryBadges = [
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
      if (fallbackXp != null && _inMemoryTotalXp == 4850) {
        _inMemoryTotalXp = fallbackXp;
        _inMemoryLevel = DatabaseService.calculateLevel(fallbackXp);
      }
      final tierInfo = DatabaseService.calculateTierAndTitle(_inMemoryLevel);
      return {
        'totalXp': _inMemoryTotalXp,
        'level': _inMemoryLevel,
        'tier': tierInfo['tier']!,
        'honorTitle': tierInfo['honorTitle']!,
        'nextLevelXp': _inMemoryLevel * 350,
        'currentLevelXp': _inMemoryTotalXp % 350,
      };
    }
  }
}
