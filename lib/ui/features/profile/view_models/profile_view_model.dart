import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/database_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/supabase_service.dart';
import 'package:isyarat/domain/models/app_settings.dart';
import 'package:isyarat/domain/models/user.dart';
import 'package:isyarat/domain/models/user_profile_stats.dart';

class ProfileViewModel extends ChangeNotifier {
  final AuthRepository authRepository;
  final LocalStorageService storageService;
  final DictionaryRepository? dictionaryRepository;
  final UserRepository? userRepository;
  final LessonRepository? lessonRepository;
  final SupabaseService? supabaseService;

  UserProfileStats _stats = const UserProfileStats();
  AppSettings _settings;
  bool _isLoading = false;

  ProfileViewModel({
    required this.authRepository,
    required this.storageService,
    this.dictionaryRepository,
    this.userRepository,
    this.lessonRepository,
    this.supabaseService,
  })  : _settings = const AppSettings() {
    _loadInitialState();
  }

  UserProfileStats get stats => _stats;
  AppSettings get settings => _settings;
  User? get currentUser => authRepository.currentUser;
  bool get isLoading => _isLoading;

  String get displayName =>
      currentUser?.nama.isNotEmpty == true ? currentUser!.nama : 'Pengguna';

  String get emailText =>
      currentUser?.email.isNotEmpty == true ? currentUser!.email : '—';

  String get handleText {
    if (currentUser?.email.isNotEmpty == true) {
      final prefix = currentUser!.email.split('@').first;
      return '@$prefix.id';
    }
    return _stats.handle;
  }

  static const List<String> _namaBulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  String get formattedJoinDate {
    final date = currentUser?.dibuatPada;
    if (date != null) {
      final bulan = _namaBulan[(date.month - 1).clamp(0, 11)];
      return 'Bergabung Sejak $bulan ${date.year}';
    }
    return 'Bergabung Sejak —';
  }

  void _loadInitialState() {
    final dominant = storageService.getDominantHand();
    final reminder = storageService.getDailyReminder();

    _settings = _settings.copyWith(
      dominantHand: dominant,
      dailyReminderEnabled: reminder,
    );

    // Angka awal yang jujur: akun baru mulai XP 0, level 1, streak 0.
    // Angka sebenarnya dimuat dari database Supabase di refreshStats().
    // completedCount hanya dipakai untuk motivasi, bukan untuk mengarang XP.
    final streak = storageService.getDailyStreak();
    final tierInfo = DatabaseService.calculateTierAndTitle(1);

    _stats = UserProfileStats(
      level: 1,
      honorTitle: tierInfo['honorTitle'] ?? _stats.honorTitle,
      tier: tierInfo['tier'] ?? _stats.tier,
      handle: handleText,
      joinDateText: formattedJoinDate,
      totalXp: 0,
      weekRank: 'Level 1',
      streakDays: streak,
      streakRecord: 'Rekor $streak hr',
      masteredSignsCount: 0,
      cameraAccuracy: 0.0,
      weeklyStudyDuration: '0m',
      dailyTarget: _stats.dailyTarget,
      dailyTargetMet: false,
      weeklyActivity: _stats.weeklyActivity,
      streakBannerMotivation: streak > 0
          ? 'Luar biasa! Kamu konsisten $streak hari berturut-turut minggu ini. Pertahankan semangatmu!'
          : 'Mulai belajar hari ini untuk memulai streak pertamamu.',
      bisindoMasteryPercentage: 0,
      fingerAlphabetPercentage: 0,
      dailySignPercentage: 0,
      deafConversationPercentage: 0,
      movementAccuracyPercentage: 0,
      badges: const [],
    );

    notifyListeners();
    refreshStats();
  }

  Future<void> refreshStats() async {
    // 1. Profil dari database Supabase (tabel profiles): XP, level, streak.
    // Akun baru di database: level 1, xp 0, streak 0.
    Map<String, dynamic>? supabaseProfile;
    Set<String> supabaseBadges = {};
    if (supabaseService != null) {
      supabaseProfile = await supabaseService!.getProfile();
      supabaseBadges = await supabaseService!.getUserBadgeNames();
    }

    // 2. Kata yang dikuasai = jumlah isyarat di modul yang sudah selesai.
    int? masteredCount;
    if (lessonRepository != null) {
      try {
        final lessons = await lessonRepository!.getLessons();
        masteredCount = lessons
            .where((l) => l.isCompleted)
            .fold<int>(0, (sum, l) => sum + l.signs.length);
      } catch (_) {}
    }

    if (userRepository != null && currentUser != null) {
      final userId = currentUser!.id;
      final streakData = await userRepository!.getUserStreak(userId);
      final studyData = await userRepository!.getWeeklyStudyStats(userId);
      final xpLevelData =
          await userRepository!.getUserXpAndLevel(userId, fallbackXp: _stats.totalXp);
      final practiceStats = await userRepository!.getPracticeAccuracyStats(userId);
      final cameraAcc =
          (practiceStats['cameraAccuracy'] as num?)?.toDouble() ?? _stats.cameraAccuracy;
      final movementAcc =
          (practiceStats['movementAccuracyPercentage'] as int?) ?? _stats.movementAccuracyPercentage;

      String masteryLabel = 'Taraf Pemula';
      if (_stats.bisindoMasteryPercentage >= 85 && cameraAcc >= 90.0) {
        masteryLabel = 'Taraf Mahir';
      } else if (_stats.bisindoMasteryPercentage >= 70) {
        masteryLabel = 'Taraf Mahir Muda';
      } else if (_stats.bisindoMasteryPercentage >= 50) {
        masteryLabel = 'Taraf Madya';
      } else {
        masteryLabel = 'Taraf Pemula';
      }

      final streak = streakData['currentStreak'] ?? _stats.streakDays;
      final maxStreak = streakData['maxStreak'] ?? streak;

      final weeklyActivityList = (studyData['weeklyActivity'] as List?)
          ?.map((e) => DailyActivityItem(
                dayLabel: e['dayLabel'] as String,
                percentage: (e['percentage'] as num).toDouble(),
                isToday: e['isToday'] as bool,
              ))
          .toList() ??
          _stats.weeklyActivity;

      List<AchievementBadge> allBadgesList = _stats.allBadges;
      List<AchievementBadge> displayedBadges = _stats.badges;
      final rawBadges = await userRepository!.getUserBadges(userId);
      if (rawBadges.isNotEmpty) {
        allBadgesList = rawBadges
            .map((b) => AchievementBadge(
                  id: b['badge_id'] as String,
                  title: b['title'] as String,
                  description: b['description'] as String? ?? '',
                  tier: b['tier'] as String? ?? 'Perunggu',
                  iconName: b['icon_name'] as String? ?? 'emoji_events',
                  isUnlocked: (b['is_unlocked'] == 1),
                  isDisplayed: (b['is_displayed'] == 1),
                  unlockedAt: b['unlocked_at'] as String?,
                ))
            .toList();
        displayedBadges =
            allBadgesList.where((b) => b.isUnlocked && b.isDisplayed).toList();
      }

      // Angka dari Supabase lebih diutamakan daripada angka lokal.
      final supabaseXp = supabaseProfile == null
          ? null
          : int.tryParse(supabaseProfile['xp']?.toString() ?? '');
      final supabaseLevel = supabaseProfile == null
          ? null
          : int.tryParse(supabaseProfile['level']?.toString() ?? '');
      final supabaseStreak = supabaseProfile == null
          ? null
          : int.tryParse(supabaseProfile['streak']?.toString() ?? '');
      final shownStreak = supabaseStreak ?? streak;
      final shownBadges = supabaseBadges.isNotEmpty
          ? allBadgesList
              .where((b) => supabaseBadges.contains(b.title))
              .map((b) => b.copyWith(isUnlocked: true, isDisplayed: true))
              .toList()
          : displayedBadges;

      _stats = _stats.copyWith(
        masteredSignsCount: masteredCount ?? _stats.masteredSignsCount,
        totalXp: supabaseXp ?? xpLevelData['totalXp'] as int? ?? _stats.totalXp,
        level: supabaseLevel ?? xpLevelData['level'] as int? ?? _stats.level,
        tier: xpLevelData['tier'] as String? ?? _stats.tier,
        honorTitle: xpLevelData['honorTitle'] as String? ?? _stats.honorTitle,
        cameraAccuracy: cameraAcc,
        movementAccuracyPercentage: movementAcc,
        masteryTierLabel: masteryLabel,
        streakDays: shownStreak,
        streakRecord: 'Rekor $maxStreak hr',
        weeklyStudyDuration:
            studyData['weeklyStudyDuration'] as String? ?? _stats.weeklyStudyDuration,
        dailyTarget: studyData['dailyTarget'] as String? ?? _stats.dailyTarget,
        dailyTargetMet: studyData['dailyTargetMet'] as bool? ?? _stats.dailyTargetMet,
        weeklyActivity: weeklyActivityList,
        streakBannerMotivation: shownStreak > 0
            ? 'Luar biasa! Kamu konsisten $shownStreak hari berturut-turut. Pertahankan semangatmu!'
            : 'Mulai belajar hari ini untuk memulai streak pertamamu.',
        allBadges: allBadgesList,
        badges: shownBadges,
      );
    } else if (supabaseProfile != null) {
      final supabaseXp =
          int.tryParse(supabaseProfile['xp']?.toString() ?? '') ?? 0;
      final supabaseLevel =
          int.tryParse(supabaseProfile['level']?.toString() ?? '') ?? 1;
      final supabaseStreak =
          int.tryParse(supabaseProfile['streak']?.toString() ?? '') ?? 0;
      _stats = _stats.copyWith(
        masteredSignsCount: masteredCount ?? _stats.masteredSignsCount,
        totalXp: supabaseXp,
        level: supabaseLevel,
        streakDays: supabaseStreak,
        streakRecord: 'Rekor $supabaseStreak hr',
        streakBannerMotivation: supabaseStreak > 0
            ? 'Luar biasa! Kamu konsisten $supabaseStreak hari berturut-turut. Pertahankan semangatmu!'
            : 'Mulai belajar hari ini untuk memulai streak pertamamu.',
      );
    } else if (masteredCount != null) {
      _stats = _stats.copyWith(masteredSignsCount: masteredCount);
    }

    if (lessonRepository != null) {
      final mastery = await lessonRepository!.getModuleMasteryStats();
      _stats = _stats.copyWith(
        bisindoMasteryPercentage:
            mastery['bisindoMasteryPercentage'] ?? _stats.bisindoMasteryPercentage,
        fingerAlphabetPercentage:
            mastery['fingerAlphabetPercentage'] ?? _stats.fingerAlphabetPercentage,
        dailySignPercentage:
            mastery['dailySignPercentage'] ?? _stats.dailySignPercentage,
        deafConversationPercentage:
            mastery['deafConversationPercentage'] ?? _stats.deafConversationPercentage,
      );
    }

    notifyListeners();
  }

  /// Mencatat waktu belajar dan menyegarkan statistik profil
  Future<void> recordStudySession(int durationSeconds,
      {int xpEarned = 0, int targetMinutes = 20}) async {
    if (userRepository != null && currentUser != null) {
      await userRepository!.recordStudyTime(
        userId: currentUser!.id,
        durationSeconds: durationSeconds,
        xpEarned: xpEarned,
        targetMinutes: targetMinutes,
      );
      await refreshStats();
    }
  }

  /// Menambah XP pengguna secara reaktif dan memperbarui level & tier
  Future<void> addXp(int xp) async {
    if (userRepository != null && currentUser != null) {
      await userRepository!.addXp(currentUser!.id, xp, currentXp: _stats.totalXp);
      await refreshStats();
    } else {
      final newXp = _stats.totalXp + xp;
      final newLevel = DatabaseService.calculateLevel(newXp);
      final tierInfo = DatabaseService.calculateTierAndTitle(newLevel);
      _stats = _stats.copyWith(
        totalXp: newXp,
        level: newLevel,
        tier: tierInfo['tier'],
        honorTitle: tierInfo['honorTitle'],
      );
      notifyListeners();
    }
  }

  Future<void> setDominantHand(String hand) async {
    _settings = _settings.copyWith(dominantHand: hand);
    await storageService.setDominantHand(hand);
    notifyListeners();
  }

  Future<void> toggleDailyReminder(bool value) async {
    _settings = _settings.copyWith(dailyReminderEnabled: value);
    await storageService.setDailyReminder(value);
    notifyListeners();
  }

  /// Mengubah visibilitas tampilan lencana di kartu profil
  Future<void> toggleBadgeVisibility(String badgeId, bool isDisplayed) async {
    if (userRepository != null && currentUser != null) {
      await userRepository!.toggleBadgeVisibility(currentUser!.id, badgeId, isDisplayed);
    }
    final updatedAll = _stats.allBadges.map((b) {
      if (b.id == badgeId) {
        return b.copyWith(isDisplayed: isDisplayed);
      }
      return b;
    }).toList();
    final updatedDisplayed = updatedAll.where((b) => b.isUnlocked && b.isDisplayed).toList();
    _stats = _stats.copyWith(
      allBadges: updatedAll,
      badges: updatedDisplayed,
    );
    notifyListeners();
  }

  /// Membuka lencana baru dan menjadikannya aktif
  Future<void> unlockBadge(String badgeId) async {
    if (userRepository != null && currentUser != null) {
      await userRepository!.unlockBadge(currentUser!.id, badgeId);
    }
    final updatedAll = _stats.allBadges.map((b) {
      if (b.id == badgeId) {
        return b.copyWith(
          isUnlocked: true,
          isDisplayed: true,
          unlockedAt: DateTime.now().toIso8601String(),
        );
      }
      return b;
    }).toList();
    final updatedDisplayed = updatedAll.where((b) => b.isUnlocked && b.isDisplayed).toList();
    _stats = _stats.copyWith(
      allBadges: updatedAll,
      badges: updatedDisplayed,
    );
    notifyListeners();
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();
    await authRepository.signOut();
    _isLoading = false;
    notifyListeners();
  }
}
