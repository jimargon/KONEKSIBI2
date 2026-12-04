class AppSettings {
  final String dominantHand; // 'kanan', 'kiri', 'kedua'
  final double sensitivityThreshold; // 50 to 95, default 75
  final int cameraFps; // 30 or 60
  final bool showSkeletonOverlay;
  final String dialect; // 'bisindo_standar', 'bisindo_percakapan', 'bisindo_alfabet'
  final String videoAngle; // 'front', 'mirror', '3d'
  final double playbackSpeed; // 0.5, 0.75, 1.0, 1.25
  final bool hapticFeedback;
  final bool ttsAudioPrompt;
  final bool highContrastOutline;
  final bool closedCaptions;
  final String textSize; // 'normal', 'besar', 'ekstra'
  final bool dailyReminderEnabled;
  final String dailyReminderTime;
  final String modelStorageInfo;
  final String cacheSizeInfo;

  const AppSettings({
    this.dominantHand = 'kanan',
    this.sensitivityThreshold = 75.0,
    this.cameraFps = 60,
    this.showSkeletonOverlay = true,
    this.dialect = 'bisindo_standar',
    this.videoAngle = 'mirror',
    this.playbackSpeed = 1.0,
    this.hapticFeedback = true,
    this.ttsAudioPrompt = true,
    this.highContrastOutline = false,
    this.closedCaptions = true,
    this.textSize = 'besar',
    this.dailyReminderEnabled = true,
    this.dailyReminderTime = '19:30 WIB',
    // Jujur: belum ada model offline di aplikasi (lihat assets/model/),
    // jadi tidak ada 142 MB yang tersimpan; cache juga mulai dari 0.
    this.modelStorageInfo = 'Belum ada',
    this.cacheSizeInfo = '0 MB',
  });

  AppSettings copyWith({
    String? dominantHand,
    double? sensitivityThreshold,
    int? cameraFps,
    bool? showSkeletonOverlay,
    String? dialect,
    String? videoAngle,
    double? playbackSpeed,
    bool? hapticFeedback,
    bool? ttsAudioPrompt,
    bool? highContrastOutline,
    bool? closedCaptions,
    String? textSize,
    bool? dailyReminderEnabled,
    String? dailyReminderTime,
    String? modelStorageInfo,
    String? cacheSizeInfo,
  }) {
    return AppSettings(
      dominantHand: dominantHand ?? this.dominantHand,
      sensitivityThreshold: sensitivityThreshold ?? this.sensitivityThreshold,
      cameraFps: cameraFps ?? this.cameraFps,
      showSkeletonOverlay: showSkeletonOverlay ?? this.showSkeletonOverlay,
      dialect: dialect ?? this.dialect,
      videoAngle: videoAngle ?? this.videoAngle,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
      ttsAudioPrompt: ttsAudioPrompt ?? this.ttsAudioPrompt,
      highContrastOutline: highContrastOutline ?? this.highContrastOutline,
      closedCaptions: closedCaptions ?? this.closedCaptions,
      textSize: textSize ?? this.textSize,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderTime: dailyReminderTime ?? this.dailyReminderTime,
      modelStorageInfo: modelStorageInfo ?? this.modelStorageInfo,
      cacheSizeInfo: cacheSizeInfo ?? this.cacheSizeInfo,
    );
  }
}

