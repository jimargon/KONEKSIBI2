import 'package:flutter/material.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/domain/models/app_settings.dart';

class SettingsViewModel extends ChangeNotifier {
  final LocalStorageService storageService;
  AppSettings _settings;
  bool _isSaving = false;
  bool _isCacheCleared = false;

  SettingsViewModel({
    required this.storageService,
  })  : _settings = const AppSettings() {
    _loadFromStorage();
  }

  AppSettings get settings => _settings;
  bool get isSaving => _isSaving;
  bool get isCacheCleared => _isCacheCleared;

  void _loadFromStorage() {
    _settings = AppSettings(
      dominantHand: storageService.getDominantHand(),
      sensitivityThreshold:
          storageService.getConfidenceThreshold() * 100, // percentage 50 - 95
      cameraFps: storageService.getCameraFps(),
      showSkeletonOverlay: storageService.getShowSkeleton(),
      dialect: storageService.getDialect(),
      videoAngle: storageService.getVideoAngle(),
      playbackSpeed: storageService.getPlaybackSpeed(),
      hapticFeedback: storageService.getHapticFeedback(),
      ttsAudioPrompt: storageService.getTtsAudioPrompt(),
      highContrastOutline: storageService.getHighContrast(),
      closedCaptions: storageService.getClosedCaptions(),
      textSize: storageService.getTextSize(),
      dailyReminderEnabled: storageService.getDailyReminder(),
      dailyReminderTime: storageService.getDailyReminderTime(),
    );
    notifyListeners();
  }

  void setDominantHand(String hand) {
    _settings = _settings.copyWith(dominantHand: hand);
    notifyListeners();
  }

  void setSensitivityThreshold(double value) {
    _settings = _settings.copyWith(sensitivityThreshold: value);
    notifyListeners();
  }

  void setCameraFps(int fps) {
    _settings = _settings.copyWith(cameraFps: fps);
    notifyListeners();
  }

  void setShowSkeleton(bool show) {
    _settings = _settings.copyWith(showSkeletonOverlay: show);
    notifyListeners();
  }

  void setDialect(String dialect) {
    _settings = _settings.copyWith(dialect: dialect);
    notifyListeners();
  }

  void setVideoAngle(String angle) {
    _settings = _settings.copyWith(videoAngle: angle);
    notifyListeners();
  }

  void setPlaybackSpeed(double speed) {
    _settings = _settings.copyWith(playbackSpeed: speed);
    notifyListeners();
  }

  void setHapticFeedback(bool enabled) {
    _settings = _settings.copyWith(hapticFeedback: enabled);
    notifyListeners();
  }

  void setTtsAudioPrompt(bool enabled) {
    _settings = _settings.copyWith(ttsAudioPrompt: enabled);
    notifyListeners();
  }

  void setHighContrast(bool enabled) {
    _settings = _settings.copyWith(highContrastOutline: enabled);
    notifyListeners();
  }

  void setClosedCaptions(bool enabled) {
    _settings = _settings.copyWith(closedCaptions: enabled);
    notifyListeners();
  }

  void setTextSize(String size) {
    _settings = _settings.copyWith(textSize: size);
    notifyListeners();
  }

  Future<void> saveSettings() async {
    _isSaving = true;
    notifyListeners();

    await storageService.setDominantHand(_settings.dominantHand);
    await storageService
        .setConfidenceThreshold(_settings.sensitivityThreshold / 100);
    await storageService.setCameraFps(_settings.cameraFps);
    await storageService.setShowSkeleton(_settings.showSkeletonOverlay);
    await storageService.setDialect(_settings.dialect);
    await storageService.setVideoAngle(_settings.videoAngle);
    await storageService.setPlaybackSpeed(_settings.playbackSpeed);
    await storageService.setHapticFeedback(_settings.hapticFeedback);
    await storageService.setTtsAudioPrompt(_settings.ttsAudioPrompt);
    await storageService.setHighContrast(_settings.highContrastOutline);
    await storageService.setClosedCaptions(_settings.closedCaptions);
    await storageService.setTextSize(_settings.textSize);
    await storageService.setDailyReminder(_settings.dailyReminderEnabled);
    await storageService.setDailyReminderTime(_settings.dailyReminderTime);

    _isSaving = false;
    notifyListeners();
  }

  Future<void> restoreDefaults() async {
    _settings = const AppSettings();
    await saveSettings();
  }

  Future<void> clearCache() async {
    _isCacheCleared = true;
    _settings = _settings.copyWith(cacheSizeInfo: '0 MB');
    notifyListeners();
  }
}
