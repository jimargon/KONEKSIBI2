class AchievementBadge {
  final String id;
  final String title;
  final String description;
  final String tier; // 'Emas', 'Perak', 'Perunggu'
  final String iconName;
  final bool isUnlocked;
  final bool isDisplayed;
  final String? unlockedAt;

  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.tier,
    required this.iconName,
    this.isUnlocked = true,
    this.isDisplayed = true,
    this.unlockedAt,
  });

  AchievementBadge copyWith({
    String? id,
    String? title,
    String? description,
    String? tier,
    String? iconName,
    bool? isUnlocked,
    bool? isDisplayed,
    String? unlockedAt,
  }) {
    return AchievementBadge(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      tier: tier ?? this.tier,
      iconName: iconName ?? this.iconName,
      isUnlocked: isUnlocked ?? this.isUnlocked,
      isDisplayed: isDisplayed ?? this.isDisplayed,
      unlockedAt: unlockedAt ?? this.unlockedAt,
    );
  }
}

class DailyActivityItem {
  final String dayLabel; // 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'
  final double percentage; // 0.0 to 1.0
  final bool isToday;

  const DailyActivityItem({
    required this.dayLabel,
    required this.percentage,
    this.isToday = false,
  });
}

class UserProfileStats {
  final int level;
  final String honorTitle;
  final String tier;
  final String handle;
  final String joinDateText;
  final int totalXp;
  final String weekRank;
  final int streakDays;
  final String streakRecord;
  final int masteredSignsCount;
  final double cameraAccuracy;
  final String weeklyStudyDuration;
  final String dailyTarget;
  final bool dailyTargetMet;
  final List<DailyActivityItem> weeklyActivity;
  final String streakBannerMotivation;
  final int bisindoMasteryPercentage;
  final int fingerAlphabetPercentage;
  final int dailySignPercentage;
  final int deafConversationPercentage;
  final int movementAccuracyPercentage;
  final String masteryTierLabel;
  final List<AchievementBadge> badges;
  final List<AchievementBadge> allBadges;

  int get unlockedBadgesCount => allBadges.where((b) => b.isUnlocked).length;
  int get totalBadgesCount => allBadges.length;

  /// Katalog lencana — sama dengan tabel badges di database Supabase
  /// (12 lencana). Semua terkunci di awal; dibuka lewat database.
  static const List<AchievementBadge> defaultCatalogBadges = [
    AchievementBadge(id: 'langkah-perdana', title: 'Langkah Perdana', description: 'Daftar pertama kali dan selesaikan pelajaran pertama.', tier: 'Perunggu', iconName: 'star', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'pelajar-abjad', title: 'Pelajar Abjad', description: 'Selesaikan modul Abjad BISINDO Dasar (A - Z).', tier: 'Perunggu', iconName: 'book', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'pelajar-angka', title: 'Pelajar Angka', description: 'Selesaikan modul Angka Dasar (0 - 9).', tier: 'Perunggu', iconName: 'book', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'penyapa-ramah', title: 'Penyapa Ramah', description: 'Selesaikan modul Sapaan & Ungkapan Sehari-hari.', tier: 'Perunggu', iconName: 'smile', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'modul-pertama', title: 'Modul Pertama Selesai', description: 'Selesaikan satu modul pertama kali (modul mana saja).', tier: 'Perunggu', iconName: 'flag', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'kuis-pertama', title: 'Kuis Pertama', description: 'Selesaikan satu kuis pertama kali, walaupun ada jawaban yang salah.', tier: 'Perunggu', iconName: 'check', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'kuis-sempurna', title: 'Kuis Sempurna', description: 'Dapatkan 5 dari 5 jawaban benar dalam satu kuis, pertama kali.', tier: 'Perunggu', iconName: 'trophy', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'penerjemah-pertama', title: 'Penerjemah Pertama', description: 'Pakai Penerjemah pertama kali (satu terjemahan selesai).', tier: 'Perunggu', iconName: 'translate', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'bookmark-pertama', title: 'Bookmark Pertama', description: 'Simpan satu isyarat pertama kali ke bookmark.', tier: 'Perunggu', iconName: 'bookmark', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'streak-7', title: 'Streak 7 Hari', description: 'Belajar 7 hari berturut-turut.', tier: 'Perunggu', iconName: 'flame', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'streak-14', title: 'Streak 14 Hari', description: 'Belajar 14 hari berturut-turut.', tier: 'Perunggu', iconName: 'flame', isUnlocked: false, isDisplayed: false),
    AchievementBadge(id: 'streak-30', title: 'Streak 30 Hari', description: 'Belajar 30 hari berturut-turut.', tier: 'Perunggu', iconName: 'flame', isUnlocked: false, isDisplayed: false),
  ];

  const UserProfileStats({
    this.level = 1,
    this.honorTitle = 'Penjelajah Isyarat Pemula',
    this.tier = 'Tier I',
    this.handle = '@pengguna.id',
    this.joinDateText = 'Bergabung Sejak —',
    this.totalXp = 0,
    this.weekRank = 'Level 1',
    this.streakDays = 0,
    this.streakRecord = 'Rekor 0 hr',
    this.masteredSignsCount = 0,
    this.cameraAccuracy = 0.0,
    this.weeklyStudyDuration = '0m',
    this.dailyTarget = 'Target: 20 mnt/hari',
    this.dailyTargetMet = false,
    this.weeklyActivity = const [
      DailyActivityItem(dayLabel: 'Sen', percentage: 0.0),
      DailyActivityItem(dayLabel: 'Sel', percentage: 0.0),
      DailyActivityItem(dayLabel: 'Rab', percentage: 0.0),
      DailyActivityItem(dayLabel: 'Kam', percentage: 0.0),
      DailyActivityItem(dayLabel: 'Jum', percentage: 0.0, isToday: true),
      DailyActivityItem(dayLabel: 'Sab', percentage: 0.0),
      DailyActivityItem(dayLabel: 'Min', percentage: 0.0),
    ],
    this.streakBannerMotivation =
        'Mulai belajar hari ini untuk memulai streak pertamamu.',
    this.bisindoMasteryPercentage = 0,
    this.fingerAlphabetPercentage = 0,
    this.dailySignPercentage = 0,
    this.deafConversationPercentage = 0,
    this.movementAccuracyPercentage = 0,
    this.masteryTierLabel = 'Taraf Pemula',
    this.badges = const [],
    this.allBadges = defaultCatalogBadges,
  });

  UserProfileStats copyWith({
    int? level,
    String? honorTitle,
    String? tier,
    String? handle,
    String? joinDateText,
    int? totalXp,
    String? weekRank,
    int? streakDays,
    String? streakRecord,
    int? masteredSignsCount,
    double? cameraAccuracy,
    String? weeklyStudyDuration,
    String? dailyTarget,
    bool? dailyTargetMet,
    List<DailyActivityItem>? weeklyActivity,
    String? streakBannerMotivation,
    int? bisindoMasteryPercentage,
    int? fingerAlphabetPercentage,
    int? dailySignPercentage,
    int? deafConversationPercentage,
    int? movementAccuracyPercentage,
    String? masteryTierLabel,
    List<AchievementBadge>? badges,
    List<AchievementBadge>? allBadges,
  }) {
    return UserProfileStats(
      level: level ?? this.level,
      honorTitle: honorTitle ?? this.honorTitle,
      tier: tier ?? this.tier,
      handle: handle ?? this.handle,
      joinDateText: joinDateText ?? this.joinDateText,
      totalXp: totalXp ?? this.totalXp,
      weekRank: weekRank ?? this.weekRank,
      streakDays: streakDays ?? this.streakDays,
      streakRecord: streakRecord ?? this.streakRecord,
      masteredSignsCount: masteredSignsCount ?? this.masteredSignsCount,
      cameraAccuracy: cameraAccuracy ?? this.cameraAccuracy,
      weeklyStudyDuration: weeklyStudyDuration ?? this.weeklyStudyDuration,
      dailyTarget: dailyTarget ?? this.dailyTarget,
      dailyTargetMet: dailyTargetMet ?? this.dailyTargetMet,
      weeklyActivity: weeklyActivity ?? this.weeklyActivity,
      streakBannerMotivation: streakBannerMotivation ?? this.streakBannerMotivation,
      bisindoMasteryPercentage: bisindoMasteryPercentage ?? this.bisindoMasteryPercentage,
      fingerAlphabetPercentage: fingerAlphabetPercentage ?? this.fingerAlphabetPercentage,
      dailySignPercentage: dailySignPercentage ?? this.dailySignPercentage,
      deafConversationPercentage: deafConversationPercentage ?? this.deafConversationPercentage,
      movementAccuracyPercentage: movementAccuracyPercentage ?? this.movementAccuracyPercentage,
      masteryTierLabel: masteryTierLabel ?? this.masteryTierLabel,
      badges: badges ?? this.badges,
      allBadges: allBadges ?? this.allBadges,
    );
  }
}

