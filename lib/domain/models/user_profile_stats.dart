class AchievementBadge {
  final String id;
  final String title;
  final String description;
  final String tier; // 'Emas', 'Perak', 'Perunggu'
  final String iconName;
  final bool isUnlocked;

  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.tier,
    required this.iconName,
    this.isUnlocked = true,
  });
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
  final List<AchievementBadge> badges;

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
        'Luar biasa! Kamu konsisten 5 hari berturut-turut minggu ini. Pertahankan semangatmu!',
    this.bisindoMasteryPercentage = 78,
    this.fingerAlphabetPercentage = 96,
    this.dailySignPercentage = 82,
    this.deafConversationPercentage = 65,
    this.movementAccuracyPercentage = 91,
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
  });
}

