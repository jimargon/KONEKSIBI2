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
  static const String _keyHasSeenOnboarding = 'key_has_seen_onboarding';
  static const String _keyBookmarkedSigns = 'key_bookmarked_signs';

  // --- Bookmark Kamus ---

  Set<String> getBookmarkedSignIds() {
    final list = _prefs.getStringList(_keyBookmarkedSigns);
    return list != null ? list.toSet() : <String>{};
  }

  bool isSignBookmarked(String signId) {
    return getBookmarkedSignIds().contains(signId);
  }

  Future<bool> toggleBookmarkSign(String signId) async {
    final set = getBookmarkedSignIds();
    if (set.contains(signId)) {
      set.remove(signId);
    } else {
      set.add(signId);
    }
    return await _prefs.setStringList(_keyBookmarkedSigns, set.toList());
  }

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

  // --- Progres & Pelajaran Selesai ---

  Future<bool> markLessonCompleted(String lessonId) async {
    final completed = getCompletedLessonIds();
    completed.add(lessonId);
    return await _prefs.setStringList(_keyCompletedLessons, completed.toList());
  }

  Set<String> getCompletedLessonIds() {
    final list = _prefs.getStringList(_keyCompletedLessons);
    return list != null ? list.toSet() : <String>{};
  }

}
