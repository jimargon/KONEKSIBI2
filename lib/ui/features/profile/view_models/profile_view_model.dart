import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/app_settings.dart';
import 'package:isyarat/domain/models/user.dart';
import 'package:isyarat/domain/models/user_profile_stats.dart';

class ProfileViewModel extends ChangeNotifier {
  final AuthRepository authRepository;
  final LocalStorageService storageService;

  UserProfileStats _stats = const UserProfileStats();
  AppSettings _settings;
  bool _isLoading = false;

  ProfileViewModel({
    required this.authRepository,
    required this.storageService,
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

    _stats = UserProfileStats(
      level: 14 + (completedCount ~/ 2),
      honorTitle: _stats.honorTitle,
      tier: _stats.tier,
      handle: handleText,
      joinDateText: _stats.joinDateText,
      totalXp: xp,
      weekRank: _stats.weekRank,
      streakDays: streak,
      streakRecord: _stats.streakRecord,
      masteredSignsCount: masteredSigns,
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

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();
    await authRepository.signOut();
    _isLoading = false;
    notifyListeners();
  }
}
