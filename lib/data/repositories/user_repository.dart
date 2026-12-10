import 'package:sqflite/sqflite.dart';
import '../../domain/models/user.dart';
import '../services/database_service.dart';

/// Repository untuk mengelola persistensi data pengguna di SQLite.
/// (Redesain 10 Des 2026: tanpa XP, level, streak, lencana, dan waktu
/// belajar — hanya data pengguna + riwayat latihan kamera untuk
/// statistik akurasi.)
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

  double _inMemoryCameraAccuracy = 0.0;
  int _inMemoryMovementAccuracy = 0;

  /// Mencatat riwayat latihan isyarat kamera
  Future<void> recordPracticeHistory({
    required String userId,
    required String tipe,
    String? signId,
    required double akurasi,
    required bool statusSukses,
  }) async {
    try {
      await databaseService.recordPracticeHistory(
        userId: userId,
        tipe: tipe,
        signId: signId,
        akurasi: akurasi,
        statusSukses: statusSukses,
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
}
