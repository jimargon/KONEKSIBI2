import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lesson_dto.dart';
import '../models/sign_dto.dart';
import '../models/user_dto.dart';
import 'app_config.dart';

/// Service penyimpanan data lokal berbasis SharedPreferences
/// Menangani sesi pengguna, pengaturan, dan cache offline materi & kamus.
class LocalStorageService {
  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  static const String _keyCurrentUser = 'key_current_user';
  static const String _keyCachedLessons = 'key_cached_lessons';
  static const String _keyCachedSigns = 'key_cached_signs';
  static const String _keyCompletedLessons = 'key_completed_lessons';
  static const String _keyConfidenceThreshold = 'key_confidence_threshold';
  static const String _keyThemeMode = 'key_theme_mode';
  static const String _keyHasSeenOnboarding = 'key_has_seen_onboarding';
  static const String _keyBookmarkedSigns = 'key_bookmarked_signs';
  static const String _keyDailyStreak = 'key_daily_streak';

  // --- Streak Harian ---

  int getDailyStreak() {
    return _prefs.getInt(_keyDailyStreak) ?? 0;
  }

  Future<bool> setDailyStreak(int days) async {
    return await _prefs.setInt(_keyDailyStreak, days);
  }

  // --- Rekor Streak (tidak pernah turun) ---

  static const String _keyBestStreak = 'key_best_streak';

  /// Rekor streak tertinggi yang pernah dicapai. Tidak pernah turun:
  /// hanya naik kalau streak saat ini (atau angka best_streak dari
  /// database) melampauinya. Dipakai Profil untuk label "Rekor x hr"
  /// — sebelumnya label itu diisi dari streak SAAT INI, jadi ikut
  /// turun saat streak reset (ronde 10).
  int getBestStreak() {
    return _prefs.getInt(_keyBestStreak) ?? 0;
  }

  Future<bool> setBestStreak(int days) async {
    return await _prefs.setInt(_keyBestStreak, days);
  }

  // --- Level & XP terakhir (keadaan awal Profil) ---

  static const String _keyCachedLevel = 'key_cached_level';
  static const String _keyCachedXp = 'key_cached_xp';

  /// Level terakhir yang diketahui dari database. Dipakai keadaan
  /// awal Profil supaya gelar kehormatan tidak sempat kembali ke
  /// Level 1 ("Penjelajah Isyarat Pemula") setiap Profil dibuka
  /// ulang, lalu berubah sendiri setelah refresh (ronde 10).
  /// Hanya placeholder pemuatan — langsung ditimpa refreshStats().
  int getCachedLevel() {
    return _prefs.getInt(_keyCachedLevel) ?? 1;
  }

  Future<bool> setCachedLevel(int level) async {
    return await _prefs.setInt(_keyCachedLevel, level);
  }

  /// XP terakhir yang diketahui dari database (pasangan level di
  /// atas, supaya keadaan awal konsisten: Level 8 dengan XP 700,
  /// bukan Level 8 dengan XP 0).
  int getCachedXp() {
    return _prefs.getInt(_keyCachedXp) ?? 0;
  }

  Future<bool> setCachedXp(int xp) async {
    return await _prefs.setInt(_keyCachedXp, xp);
  }

  // --- Waktu belajar hari ini (tahan reload di Web) ---

  static const String _keyStudySecondsToday = 'key_study_seconds_today';
  static const String _keyStudySecondsDate = 'key_study_seconds_date';

  /// Kunci tanggal hari ini (lokal, yyyy-MM-dd) untuk pasangan kunci
  /// di atas.
  static String _todayKey() {
    final now = DateTime.now();
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '${now.year}-$mm-$dd';
  }

  /// Detik belajar yang tercatat HARI INI. Dipakai UserRepository
  /// saat SQLite tidak tersedia (Web): tanpa ini waktu belajar hanya
  /// hidup di memori sesi dan kembali ke 0 setiap reload. Kalau
  /// tanggal yang tersimpan bukan hari ini, kembalikan 0 (hari baru
  /// mulai dari nol lagi).
  int getStudySecondsToday() {
    final date = _prefs.getString(_keyStudySecondsDate);
    if (date != _todayKey()) return 0;
    return _prefs.getInt(_keyStudySecondsToday) ?? 0;
  }

  Future<bool> setStudySecondsToday(int seconds) async {
    final ok = await _prefs.setInt(_keyStudySecondsToday, seconds);
    if (!ok) return false;
    return await _prefs.setString(_keyStudySecondsDate, _todayKey());
  }

  // --- Notifikasi yang sudah dibaca ---

  static const String _keyReadNotifications = 'key_read_notifications';

  Set<String> getReadNotificationIds() {
    final list = _prefs.getStringList(_keyReadNotifications);
    return list != null ? list.toSet() : <String>{};
  }

  Future<bool> markNotificationRead(String id) async {
    final set = getReadNotificationIds()..add(id);
    return await _prefs.setStringList(_keyReadNotifications, set.toList());
  }

  Future<bool> markAllNotificationsRead(Iterable<String> ids) async {
    final set = getReadNotificationIds()..addAll(ids);
    return await _prefs.setStringList(_keyReadNotifications, set.toList());
  }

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

  // --- Pengaturan Aplikasi ---

  static const String _keyDominantHand = 'key_dominant_hand';
  static const String _keyCameraFps = 'key_camera_fps';
  static const String _keyShowSkeleton = 'key_show_skeleton';
  static const String _keyDialect = 'key_dialect';
  static const String _keyVideoAngle = 'key_video_angle';
  static const String _keyPlaybackSpeed = 'key_playback_speed';
  static const String _keyHapticFeedback = 'key_haptic_feedback';
  static const String _keyTtsAudioPrompt = 'key_tts_audio_prompt';
  static const String _keyHighContrast = 'key_high_contrast';
  static const String _keyClosedCaptions = 'key_closed_captions';
  static const String _keyTextSize = 'key_text_size';
  static const String _keyDailyReminder = 'key_daily_reminder';
  static const String _keyDailyReminderTime = 'key_daily_reminder_time';

  String getDominantHand() => _prefs.getString(_keyDominantHand) ?? 'kanan';
  Future<bool> setDominantHand(String hand) => _prefs.setString(_keyDominantHand, hand);

  int getCameraFps() => _prefs.getInt(_keyCameraFps) ?? 60;
  Future<bool> setCameraFps(int fps) => _prefs.setInt(_keyCameraFps, fps);

  bool getShowSkeleton() => _prefs.getBool(_keyShowSkeleton) ?? true;
  Future<bool> setShowSkeleton(bool show) => _prefs.setBool(_keyShowSkeleton, show);

  String getDialect() => _prefs.getString(_keyDialect) ?? 'bisindo_standar';
  Future<bool> setDialect(String dialect) => _prefs.setString(_keyDialect, dialect);

  String getVideoAngle() => _prefs.getString(_keyVideoAngle) ?? 'mirror';
  Future<bool> setVideoAngle(String angle) => _prefs.setString(_keyVideoAngle, angle);

  double getPlaybackSpeed() => _prefs.getDouble(_keyPlaybackSpeed) ?? 1.0;
  Future<bool> setPlaybackSpeed(double speed) => _prefs.setDouble(_keyPlaybackSpeed, speed);

  bool getHapticFeedback() => _prefs.getBool(_keyHapticFeedback) ?? true;
  Future<bool> setHapticFeedback(bool enabled) => _prefs.setBool(_keyHapticFeedback, enabled);

  bool getTtsAudioPrompt() => _prefs.getBool(_keyTtsAudioPrompt) ?? true;
  Future<bool> setTtsAudioPrompt(bool enabled) => _prefs.setBool(_keyTtsAudioPrompt, enabled);

  bool getHighContrast() => _prefs.getBool(_keyHighContrast) ?? false;
  Future<bool> setHighContrast(bool enabled) => _prefs.setBool(_keyHighContrast, enabled);

  bool getClosedCaptions() => _prefs.getBool(_keyClosedCaptions) ?? true;
  Future<bool> setClosedCaptions(bool enabled) => _prefs.setBool(_keyClosedCaptions, enabled);

  String getTextSize() => _prefs.getString(_keyTextSize) ?? 'besar';
  Future<bool> setTextSize(String size) => _prefs.setString(_keyTextSize, size);

  bool getDailyReminder() => _prefs.getBool(_keyDailyReminder) ?? true;
  Future<bool> setDailyReminder(bool enabled) => _prefs.setBool(_keyDailyReminder, enabled);

  String getDailyReminderTime() => _prefs.getString(_keyDailyReminderTime) ?? '19:30 WIB';
  Future<bool> setDailyReminderTime(String time) => _prefs.setString(_keyDailyReminderTime, time);

  Future<bool> setConfidenceThreshold(double threshold) async {
    return await _prefs.setDouble(_keyConfidenceThreshold, threshold);
  }

  double getConfidenceThreshold() {
    return _prefs.getDouble(_keyConfidenceThreshold) ?? AppConfig.defaultConfidenceThreshold;
  }

  Future<bool> setThemeMode(String mode) async {
    return await _prefs.setString(_keyThemeMode, mode);
  }

  String getThemeMode() {
    return _prefs.getString(_keyThemeMode) ?? 'system';
  }
}

