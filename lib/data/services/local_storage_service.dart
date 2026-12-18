import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lesson_dto.dart';
import '../models/sign_dto.dart';
import '../models/user_dto.dart';

/// Service penyimpanan data lokal berbasis SharedPreferences
/// Menangani sesi pengguna, pengaturan, dan cache offline materi & kamus.
class LocalStorageService {
  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  static const String _keyCurrentUser = 'key_current_user';
  static const String _keyCachedLessons = 'key_cached_lessons';
  static const String _keyCachedSigns = 'key_cached_signs';
  static const String _keyCompletedLessons = 'key_completed_lessons';
  static const String _keyCompletedSigns = 'key_completed_signs';
  static const String _keyHasSeenOnboarding = 'key_has_seen_onboarding';

  // Kunci per akun: pelajaran selesai disimpan per pengguna yang
  // sedang login (id pengguna ditambahkan ke kunci), supaya akun
  // baru / akun lain di perangkat yang sama TIDAK mewarisi progres
  // akun sebelumnya. Sebelumnya kuncinya sama untuk semua akun,
  // jadi akun baru langsung menampilkan modul 100% milik akun lama
  // (ditemukan 10 Des 2026 pada akun Muse Test 4). Kalau belum ada
  // pengguna yang login, dipakai kunci lama (tanpa akhiran).

  String _perUserKey(String base) {
    final userId = getUser()?.id;
    if (userId == null || userId.isEmpty) return base;
    return '${base}_$userId';
  }

  String get _completedLessonsKey => _perUserKey(_keyCompletedLessons);

  String get _completedSignsKey => _perUserKey(_keyCompletedSigns);

  // --- Onboarding ---

  bool get hasSeenOnboarding => _prefs.getBool(_keyHasSeenOnboarding) ?? false;

  Future<bool> setOnboardingCompleted() async {
    return await _prefs.setBool(_keyHasSeenOnboarding, true);
  }

  // --- Sesi Pengguna ---

  Future<bool> saveUser(UserDto user) async {
    final jsonStr = jsonEncode(user.toJson());
    return await _prefs.setString(_keyCurrentUser, jsonStr);
  }

  UserDto? getUser() {
    final jsonStr = _prefs.getString(_keyCurrentUser);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return UserDto.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  bool get isLoggedIn => getUser() != null;

  Future<bool> clearSession() async {
    return await _prefs.remove(_keyCurrentUser);
  }

  // --- Cache Offline Materi (/lessons) ---

  Future<bool> saveCachedLessons(List<LessonDto> lessons) async {
    final list = lessons.map((l) => l.toJson()).toList();
    return await _prefs.setString(_keyCachedLessons, jsonEncode(list));
  }

  List<LessonDto>? getCachedLessons() {
    final jsonStr = _prefs.getString(_keyCachedLessons);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final list = jsonDecode(jsonStr) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map((item) => LessonDto.fromJson(item))
          .toList();
    } catch (_) {
      return null;
    }
  }

  // --- Cache Offline Kamus (/signs) ---

  Future<bool> saveCachedSigns(List<SignDto> signs) async {
    final list = signs.map((s) => s.toJson()).toList();
    return await _prefs.setString(_keyCachedSigns, jsonEncode(list));
  }

  List<SignDto>? getCachedSigns() {
    final jsonStr = _prefs.getString(_keyCachedSigns);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final list = jsonDecode(jsonStr) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map((item) => SignDto.fromJson(item))
          .toList();
    } catch (_) {
      return null;
    }
  }

  // --- Pelajaran Selesai (cache lokal lama) ---
  // Daftar modul yang pernah selesai penuh di perangkat ini. Sejak
  // 17 Desember 2026 persen modul murni dihitung dari isyarat yang
  // ditandai selesai (progres_isyarat_pengguna); daftar ini hanya pengaman
  // tampilan untuk modul lama yang selesai sebelum ada progres per
  // isyarat, supaya persennya tidak tiba-tiba jatuh ke 0 sebelum
  // baris per isyaratnya ada (backfill SQL).

  Future<bool> markLessonCompleted(String lessonId) async {
    final completed = getCompletedLessonIds();
    completed.add(lessonId);
    return await _prefs.setStringList(
      _completedLessonsKey,
      completed.toList(),
    );
  }

  Future<bool> removeCompletedLessonId(String lessonId) async {
    final completed = getCompletedLessonIds();
    completed.remove(lessonId);
    return await _prefs.setStringList(
      _completedLessonsKey,
      completed.toList(),
    );
  }

  Set<String> getCompletedLessonIds() {
    final list = _prefs.getStringList(_completedLessonsKey);
    return list != null ? list.toSet() : <String>{};
  }

  // --- Progres per isyarat (17 Desember 2026) ---
  // Id isyarat yang ditandai selesai, per akun seperti pelajaran
  // selesai di atas. Diselaraskan dengan tabel progres_isyarat_pengguna di
  // Supabase saat masuk/daftar (server yang menang), supaya akun baru
  // tidak mewarisi progres akun lain di perangkat yang sama.

  Future<bool> replaceCompletedSignIds(Set<String> ids) async {
    return await _prefs.setStringList(
      _completedSignsKey,
      ids.toList(),
    );
  }

  Future<bool> setSignCompleted(String signId, bool selesai) async {
    final completed = getCompletedSignIds();
    if (selesai) {
      completed.add(signId);
    } else {
      completed.remove(signId);
    }
    return await _prefs.setStringList(
      _completedSignsKey,
      completed.toList(),
    );
  }

  Set<String> getCompletedSignIds() {
    final list = _prefs.getStringList(_completedSignsKey);
    return list != null ? list.toSet() : <String>{};
  }

}
