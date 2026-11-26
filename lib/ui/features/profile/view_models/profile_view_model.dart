import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/database_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/app_settings.dart';
import 'package:isyarat/domain/models/user.dart';
import 'package:isyarat/domain/models/user_profile_stats.dart';

class ProfileViewModel extends ChangeNotifier {
  final AuthRepository authRepository;
  final LocalStorageService storageService;
  final DictionaryRepository? dictionaryRepository;
  final UserRepository? userRepository;
  final LessonRepository? lessonRepository;

  UserProfileStats _stats = const UserProfileStats();
  AppSettings _settings;
  bool _isLoading = false;

  ProfileViewModel({
    required this.authRepository,
    required this.storageService,
    this.dictionaryRepository,
    this.userRepository,
    this.lessonRepository,
  })  : _settings = const AppSettings() {
    _loadInitialState();
  }

  UserProfileStats get stats => _stats;
  AppSettings get settings => _settings;
  User? get currentUser => authRepository.currentUser;
  bool get isLoading => _isLoading;

  String get displayName =>
      currentUser?.nama.isNotEmpty == true ? currentUser!.nama : 'Budi Santoso';

  String get emailText =>
      currentUser?.email.isNotEmpty == true ? currentUser!.email : 'budi@isyarat.app';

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
    return 'Bergabung Sejak Januari 2024';
  }

  void _loadInitialState() {
    final completedCount = storageService.getCompletedLessonIds().length;
    final dominant = storageService.getDominantHand();
    final reminder = storageService.getDailyReminder();

    _settings = _settings.copyWith(
      dominantHand: dominant,
      dailyReminderEnabled: reminder,
    );

    // Dynamic stats based on completed lessons
    final xp = 4850 + (completedCount * 120);
    final masteredSigns = 142 + (completedCount * 4);
    final streak = storageService.getDailyStreak();
    final level = 14 + (completedCount ~/ 2);
    final tierInfo = DatabaseService.calculateTierAndTitle(level);

    final initialSignsCount = dictionaryRepository != null
        ? DictionaryRepository.defaultBisindoSigns.length
        : masteredSigns;

    _stats = UserProfileStats(
      level: level,
      honorTitle: tierInfo['honorTitle'] ?? _stats.honorTitle,
      tier: tierInfo['tier'] ?? _stats.tier,
      handle: handleText,
      joinDateText: formattedJoinDate,
      totalXp: xp,
      weekRank: _stats.weekRank,
      streakDays: streak,
      streakRecord: _stats.streakRecord,
      masteredSignsCount: initialSignsCount,
      cameraAccuracy: _stats.cameraAccuracy,
      weeklyStudyDuration: _stats.weeklyStudyDuration,
      dailyTarget: _stats.dailyTarget,
      dailyTargetMet: _stats.dailyTargetMet,
      weeklyActivity: _stats.weeklyActivity,
      streakBannerMotivation:
          'Luar biasa! Kamu konsisten $streak hari berturut-turut minggu ini. Pertahankan semangatmu!',
      bisindoMasteryPercentage: _stats.bisindoMasteryPercentage,
      fingerAlphabetPercentage: _stats.fingerAlphabetPercentage,
      dailySignPercentage: _stats.dailySignPercentage,
      deafConversationPercentage: _stats.deafConversationPercentage,
      movementAccuracyPercentage: _stats.movementAccuracyPercentage,
      badges: _stats.badges,
    );

    notifyListeners();
    refreshStats();
  }

  Future<void> refreshStats() async {
    int? realCount;
    if (dictionaryRepository != null) {
      realCount = await dictionaryRepository!.getTotalSignCount();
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

      String masteryLabel = 'Taraf Mahir Muda';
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
      final maxStreak = streakData['maxStreak'] ?? 24;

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

      _stats = _stats.copyWith(
        masteredSignsCount: realCount ?? _stats.masteredSignsCount,
        totalXp: xpLevelData['totalXp'] as int? ?? _stats.totalXp,
        level: xpLevelData['level'] as int? ?? _stats.level,
        tier: xpLevelData['tier'] as String? ?? _stats.tier,
        honorTitle: xpLevelData['honorTitle'] as String? ?? _stats.honorTitle,
        cameraAccuracy: cameraAcc,
        movementAccuracyPercentage: movementAcc,
        masteryTierLabel: masteryLabel,
        streakDays: streak,
        streakRecord: 'Rekor $maxStreak hr',
        weeklyStudyDuration:
            studyData['weeklyStudyDuration'] as String? ?? _stats.weeklyStudyDuration,
        dailyTarget: studyData['dailyTarget'] as String? ?? _stats.dailyTarget,
        dailyTargetMet: studyData['dailyTargetMet'] as bool? ?? _stats.dailyTargetMet,
        weeklyActivity: weeklyActivityList,
        streakBannerMotivation:
            'Luar biasa! Kamu konsisten $streak hari berturut-turut. Pertahankan semangatmu!',
        allBadges: allBadgesList,
        badges: displayedBadges,
      );
    } else if (realCount != null) {
      _stats = _stats.copyWith(masteredSignsCount: realCount);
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
