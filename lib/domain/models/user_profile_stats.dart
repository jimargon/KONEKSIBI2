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

  static const List<AchievementBadge> defaultCatalogBadges = [
    AchievementBadge(
      id: 'b1',
      title: 'Tangan Cepat',
      description: '10 gestur akurat tanpa jeda',
      tier: 'Emas',
      iconName: 'speed',
      isUnlocked: true,
      isDisplayed: true,
    ),
    AchievementBadge(
      id: 'b2',
      title: 'Kamera Master',
      description: 'Akurasi >90% selama 7 hari',
      tier: 'Perak',
      iconName: 'photo_camera',
      isUnlocked: true,
      isDisplayed: true,
    ),
    AchievementBadge(
      id: 'b3',
      title: 'Sahabat Tuli',
      description: 'Tuntas modul Budaya Tuli',
      tier: 'Emas',
      iconName: 'diversity_1',
      isUnlocked: true,
      isDisplayed: true,
    ),
    AchievementBadge(
      id: 'b4',
      title: 'Streak 14 Hari',
      description: '2 pekan aktif berturut-turut',
      tier: 'Perunggu',
      iconName: 'event_available',
      isUnlocked: true,
      isDisplayed: true,
    ),
    AchievementBadge(
      id: 'b5',
      title: 'Langkah Perdana',
      description: 'Selesaikan pelajaran isyarat pertamamu',
      tier: 'Perunggu',
      iconName: 'flag',
      isUnlocked: true,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b6',
      title: 'Kolektor Kata',
      description: 'Simpan 10 kosakata baru ke kamus',
      tier: 'Perunggu',
      iconName: 'bookmark',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b7',
      title: 'Presisi Tinggi',
      description: 'Capai skor akurasi 98% dalam latihan gestur',
      tier: 'Perak',
      iconName: 'verified',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b8',
      title: 'Alfabet Jari Tuntas',
      description: 'Kuasai seluruh huruf alfabet jari A-Z',
      tier: 'Perak',
      iconName: 'spellcheck',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b9',
      title: 'Pejuang Konsisten',
      description: 'Capai streak belajar 30 hari tanpa putus',
      tier: 'Emas',
      iconName: 'local_fire_department',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b10',
      title: 'Penjelajah Dialek',
      description: 'Pelajari isyarat varian dari 3 daerah berbeda',
      tier: 'Perak',
      iconName: 'travel_explore',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b11',
      title: 'Juara Kuis',
      description: 'Raih nilai 100 di kuis evaluasi isyarat',
      tier: 'Perak',
      iconName: 'school',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b12',
      title: 'Ketekunan Emas',
      description: 'Total durasi belajar mencapai lebih dari 10 jam',
      tier: 'Emas',
      iconName: 'timer',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b13',
      title: 'Bintang Komunikasi',
      description: 'Kuasai seluruh modul Percakapan Sehari-hari',
      tier: 'Emas',
      iconName: 'forum',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b14',
      title: 'Pembelajar Malam',
      description: 'Lakukan sesi latihan isyarat di atas jam 8 malam',
      tier: 'Perunggu',
      iconName: 'dark_mode',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b15',
      title: 'Fokus Pagi',
      description: 'Lakukan sesi latihan isyarat sebelum jam 9 pagi',
      tier: 'Perunggu',
      iconName: 'wb_sunny',
      isUnlocked: false,
      isDisplayed: false,
    ),
    AchievementBadge(
      id: 'b16',
      title: 'Mahaguru Isyarat',
      description: 'Buka level 20 dan capai gelar Mahaguru Nusantara',
      tier: 'Emas',
      iconName: 'military_tech',
      isUnlocked: false,
      isDisplayed: false,
    ),
  ];

  const UserProfileStats({
    this.level = 14,
    this.honorTitle = 'Pejuang Isyarat Tangguh',
    this.tier = 'Tier III',
    this.handle = '@budisantoso.id',
    this.joinDateText = 'Bergabung sejak Jan 2024',
    this.totalXp = 4850,
    this.weekRank = '#12 Minggu',
    this.streakDays = 18,
    this.streakRecord = 'Rekor 24 hr',
    this.masteredSignsCount = 142,
    this.cameraAccuracy = 91.4,
    this.weeklyStudyDuration = '3j 45m',
    this.dailyTarget = 'Target: 20 mnt/hari',
    this.dailyTargetMet = true,
    this.weeklyActivity = const [
      DailyActivityItem(dayLabel: 'Sen', percentage: 0.65),
      DailyActivityItem(dayLabel: 'Sel', percentage: 0.85),
      DailyActivityItem(dayLabel: 'Rab', percentage: 0.50),
      DailyActivityItem(dayLabel: 'Kam', percentage: 1.00),
      DailyActivityItem(dayLabel: 'Jum', percentage: 0.90, isToday: true),
      DailyActivityItem(dayLabel: 'Sab', percentage: 0.20),
      DailyActivityItem(dayLabel: 'Min', percentage: 0.15),
    ],
    this.streakBannerMotivation =
        'Luar biasa! Kamu konsisten 18 hari berturut-turut. Pertahankan semangatmu!',
    this.bisindoMasteryPercentage = 78,
    this.fingerAlphabetPercentage = 96,
    this.dailySignPercentage = 82,
    this.deafConversationPercentage = 65,
    this.movementAccuracyPercentage = 91,
    this.masteryTierLabel = 'Taraf Mahir Muda',
    this.badges = const [
      AchievementBadge(
        id: 'b1',
        title: 'Tangan Cepat',
        description: '10 gestur akurat tanpa jeda',
        tier: 'Emas',
        iconName: 'speed',
      ),
      AchievementBadge(
        id: 'b2',
        title: 'Kamera Master',
        description: 'Akurasi >90% selama 7 hari',
        tier: 'Perak',
        iconName: 'photo_camera',
      ),
      AchievementBadge(
        id: 'b3',
        title: 'Sahabat Tuli',
        description: 'Tuntas modul Budaya Tuli',
        tier: 'Emas',
        iconName: 'diversity_1',
      ),
      AchievementBadge(
        id: 'b4',
        title: 'Streak 14 Hari',
        description: '2 pekan aktif berturut-turut',
        tier: 'Perunggu',
        iconName: 'event_available',
      ),
    ],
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

