import 'package:flutter/material.dart';
import 'package:isyarat/data/repositories/auth_repository.dart';
import 'package:isyarat/data/repositories/dictionary_repository.dart';
import 'package:isyarat/data/repositories/lesson_repository.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/database_service.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/profile_sync.dart';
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
    // Profil hidup di IndexedStack dan tidak dibuat ulang saat pindah
    // tab: dengarkan sinyal perubahan progres (misalnya setelah kuis
    // selesai) supaya angkanya langsung dimuat ulang dari Supabase.
    ProfileSync.version.addListener(_onProfileChanged);
    // Sinyal ringan waktu belajar: muat ulang statistik saja (refreshStats
    // tidak menampilkan spinner), supaya "Waktu Belajar" naik bersamaan
    // dengan "Target Harian" di Beranda.
    ProfileSync.studyTimeVersion.addListener(_onProfileChanged);
    _loadInitialState();
  }

  void _onProfileChanged() {
    refreshStats();
  }

  @override
  void dispose() {
    ProfileSync.version.removeListener(_onProfileChanged);
    ProfileSync.studyTimeVersion.removeListener(_onProfileChanged);
    super.dispose();
  }

  UserProfileStats get stats => _stats;
  AppSettings get settings => _settings;
  User? get currentUser => authRepository.currentUser;
  bool get isLoading => _isLoading;

  String get displayName =>
      currentUser?.nama.isNotEmpty == true ? currentUser!.nama : 'Pengguna';

  String get emailText =>
      currentUser?.email.isNotEmpty == true ? currentUser!.email : '—';

  // handleText DIHAPUS (ronde 4, item 9): getter ini membuat handle
  // palsu dari email ('@$prefix.id', misalnya
  // '@muse.test2.koneksibi.id') dan Profil menampilkannya sebagai
  // pengganti email. Email asli sudah ada di getter emailText di
  // atas dan dipakai langsung oleh profile_view.dart sekarang.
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
    // Rekor awal dari cache lokal (ronde 10): bukan streak saat ini,
    // supaya label "Rekor" tidak ikut turun saat streak reset.
    final cachedBest = storageService.getBestStreak();
    final bestStreak = cachedBest > streak ? cachedBest : streak;
    // Keadaan awal dari level + XP terakhir yang diketahui (ronde 10):
    // sebelumnya gelar selalu dihitung dari Level 1 ("Penjelajah
    // Isyarat Pemula") di sini, lalu berubah sendiri menjadi gelar
    // level sebenarnya setelah refresh — gelar harus diturunkan dari
    // level yang SAMA di semua tempat. Nilai ini hanya placeholder
    // pemuatan; refreshStats() langsung menimpanya dari database.
    final cachedLevel = storageService.getCachedLevel();
    final cachedXp = storageService.getCachedXp();
    final tierInfo = DatabaseService.calculateTierAndTitle(cachedLevel);

    _stats = UserProfileStats(
      level: cachedLevel,
      honorTitle: tierInfo['honorTitle'] ?? _stats.honorTitle,
      tier: tierInfo['tier'] ?? _stats.tier,
      joinDateText: formattedJoinDate,
      totalXp: cachedXp,
      weekRank: 'Level $cachedLevel',
      streakDays: streak,
      streakRecord: 'Rekor $bestStreak hr',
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

  bool _isRefreshing = false;

  Future<void> refreshStats() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    try {
      await _refreshStatsUnsafe();
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _refreshStatsUnsafe() async {
    // 0. Sinkronisasi lencana dulu: lencana yang syaratnya sudah
    //    terpenuhi tapi belum tercatat (mis. 'Bookmark Pertama' dari
    //    bookmark yang sudah tersimpan) ikut kebuka saat Profil dibuka.
    //    Sebelumnya backfill ini hanya jalan lewat _saveQuizInBackground
    //    setelah kuis selesai, jadi lencana baru kebuka setelah kuis
    //    berikutnya, bukan saat aksinya dilakukan.
    if (supabaseService != null) {
      try {
        await supabaseService!.syncEarnedBadges();
      } catch (_) {}
    }

    // 1. Profil + lencana dari database Supabase, diambil PARALEL.
    //    Sebelumnya berurutan satu per satu sehingga Profil lama
    //    dimuat; sekarang sekali jalan dan jauh lebih cepat.
    Map<String, dynamic>? supabaseProfile;
    Set<String> supabaseBadges = {};
    List<Map<String, dynamic>> supabaseBadgeCatalog = [];
    if (supabaseService != null) {
      final fetched = await Future.wait([
        supabaseService!.getProfile(),
        supabaseService!.getUserBadgeNames(),
        supabaseService!.getBadges(),
      ]);
      supabaseProfile = fetched[0] as Map<String, dynamic>?;
      supabaseBadges = fetched[1] as Set<String>;
      supabaseBadgeCatalog = fetched[2] as List<Map<String, dynamic>>;
    }

    // 2. Kata yang dikuasai + statistik penguasaan modul.
    int? masteredCount;
    Map<String, int> mastery = {};
    if (lessonRepository != null) {
      try {
        final lessons = await lessonRepository!.getLessons();
        masteredCount = lessons
            .where((l) => l.isCompleted)
            .fold<int>(0, (sum, l) => sum + l.signs.length);
      } catch (_) {}
      try {
        mastery = await lessonRepository!.getModuleMasteryStats();
      } catch (_) {}
    }

    // 3. Data lokal (SQLite) — cepat, untuk streak lokal, durasi
    //    belajar mingguan, dan akurasi kamera.
    int localStreak = _stats.streakDays;
    int localMaxStreak = _stats.streakDays;
    int localXp = _stats.totalXp;
    int localLevel = _stats.level;
    double cameraAcc = _stats.cameraAccuracy;
    int movementAcc = _stats.movementAccuracyPercentage;
    String weeklyStudyDuration = _stats.weeklyStudyDuration;
    String dailyTarget = _stats.dailyTarget;
    bool dailyTargetMet = _stats.dailyTargetMet;
    List<DailyActivityItem> weeklyActivityList = _stats.weeklyActivity;
    List<Map<String, dynamic>> rawBadges = [];
    if (userRepository != null && currentUser != null) {
      final userId = currentUser!.id;
      final streakData = await userRepository!.getUserStreak(userId);
      final studyData = await userRepository!.getWeeklyStudyStats(userId);
      final xpLevelData =
          await userRepository!.getUserXpAndLevel(userId, fallbackXp: _stats.totalXp);
      final practiceStats = await userRepository!.getPracticeAccuracyStats(userId);
      cameraAcc =
          (practiceStats['cameraAccuracy'] as num?)?.toDouble() ?? cameraAcc;
      movementAcc =
          (practiceStats['movementAccuracyPercentage'] as int?) ?? movementAcc;
      localStreak = streakData['currentStreak'] ?? localStreak;
      localMaxStreak = streakData['maxStreak'] ?? localStreak;
      localXp = xpLevelData['totalXp'] as int? ?? localXp;
      localLevel = xpLevelData['level'] as int? ?? localLevel;
      weeklyStudyDuration =
          studyData['weeklyStudyDuration'] as String? ?? weeklyStudyDuration;
      dailyTarget = studyData['dailyTarget'] as String? ?? dailyTarget;
      dailyTargetMet =
          studyData['dailyTargetMet'] as bool? ?? dailyTargetMet;
      weeklyActivityList = (studyData['weeklyActivity'] as List?)
              ?.map((e) => DailyActivityItem(
                    dayLabel: e['dayLabel'] as String,
                    percentage: (e['percentage'] as num).toDouble(),
                    isToday: e['isToday'] as bool,
                  ))
              .toList() ??
          weeklyActivityList;
      rawBadges = await userRepository!.getUserBadges(userId);
    }

    // 4. Lencana: katalog + status buka dari SUPABASE adalah sumber
    //    kebenaran (satu-satunya yang ditulis saat kuis selesai).
    //    Sebelumnya daftar lencana dibaca dari SQLite lokal yang tidak
    //    pernah dibuka oleh awardBadge, sehingga halaman lencana selalu
    //    menampilkan 0/12 walau database sudah mencatat lencananya.
    //    Fallback ke katalog lokal hanya kalau database tidak bisa
    //    dijangkau (offline).
    List<AchievementBadge> allBadgesList = _stats.allBadges;
    if (supabaseBadgeCatalog.isNotEmpty) {
      allBadgesList = supabaseBadgeCatalog.map((row) {
        final title = row['nama']?.toString() ?? '';
        final unlocked = supabaseBadges.contains(title);
        final description = (row['deskripsi']?.toString().isNotEmpty == true)
            ? row['deskripsi'].toString()
            : (row['syarat']?.toString() ?? '');
        return AchievementBadge(
          id: row['id']?.toString() ?? title,
          title: title,
          description: description,
          tier: 'Perunggu',
          iconName: row['ikon']?.toString() ?? 'emoji_events',
          isUnlocked: unlocked,
          isDisplayed: unlocked,
        );
      }).toList();
    } else if (rawBadges.isNotEmpty) {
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
    }
    final displayedBadges =
        allBadgesList.where((b) => b.isUnlocked && b.isDisplayed).toList();

    // 5. Angka yang ditampilkan: Supabase lebih diutamakan (satu sumber
    //    kebenaran untuk XP, level, dan streak di semua layar).
    final supabaseXp = supabaseProfile == null
        ? null
        : int.tryParse(supabaseProfile['xp']?.toString() ?? '');
    final supabaseLevel = supabaseProfile == null
        ? null
        : int.tryParse(supabaseProfile['level']?.toString() ?? '');
    final supabaseStreak = supabaseProfile == null
        ? null
        : int.tryParse(supabaseProfile['streak']?.toString() ?? '');
    final shownStreak = supabaseStreak ?? localStreak;
    final shownLevel = supabaseLevel ?? localLevel;

    // Rekor streak (ronde 10): SATU angka yang tidak pernah turun.
    // Sebelumnya label "Rekor" diisi dari streak SAAT INI
    // (supabaseStreak), jadi saat streak reset karena jeda hari,
    // rekor ikut turun. Sekarang rekor = nilai terbesar dari semua
    // sumber yang ada: best_streak di kolom progres Supabase
    // (dijaga fungsi tambah_xp), cache lokal, max lokal, dan streak
    // saat ini. Kalau database belum dijalankan ulang (best_streak
    // belum ada di progres), cache lokal tetap menjaga rekor.
    final progresRaw = supabaseProfile?['progres'];
    final progresMap = progresRaw is Map
        ? Map<String, dynamic>.from(progresRaw)
        : <String, dynamic>{};
    final supabaseBest =
        int.tryParse(progresMap['best_streak']?.toString() ?? '');
    final storedBest = storageService.getBestStreak();
    var bestStreak = shownStreak;
    for (final candidate in [supabaseBest, storedBest, localMaxStreak]) {
      if (candidate != null && candidate > bestStreak) {
        bestStreak = candidate;
      }
    }
    // Simpan kembali ke cache lokal supaya rekor tetap benar walau
    // database belum di-run ulang.
    if (bestStreak > storedBest) {
      try {
        await storageService.setBestStreak(bestStreak);
      } catch (_) {}
    }
    final bisindo = mastery['bisindoMasteryPercentage'] ??
        _stats.bisindoMasteryPercentage;
    final finger = mastery['fingerAlphabetPercentage'] ??
        _stats.fingerAlphabetPercentage;
    final daily = mastery['dailySignPercentage'] ??
        _stats.dailySignPercentage;
    final deaf = mastery['deafConversationPercentage'] ??
        _stats.deafConversationPercentage;

    String masteryLabel = 'Taraf Pemula';
    if (bisindo >= 85 && cameraAcc >= 90.0) {
      masteryLabel = 'Taraf Mahir';
    } else if (bisindo >= 70) {
      masteryLabel = 'Taraf Mahir Muda';
    } else if (bisindo >= 50) {
      masteryLabel = 'Taraf Madya';
    }

    // Gelar + tier diturunkan dari level yang SAMA dengan yang
    // ditampilkan avatar dan kartu XP (shownLevel — level Supabase,
    // cadangan level lokal). Sebelumnya gelar diambil dari jalur
    // lokal (SQLite / memori) yang levelnya bisa berbeda dari level
    // Supabase, jadi gelar berubah-ubah sendiri ("Penjelajah Isyarat
    // Pemula" vs "Pembelajar Isyarat Gigih") — ronde 10.
    final shownTierInfo = DatabaseService.calculateTierAndTitle(shownLevel);

    // Simpan level + XP terakhir ke cache lokal untuk keadaan awal
    // Profil berikutnya (ronde 10 — gelar tidak kembali ke Level 1
    // setiap Profil dibuka ulang).
    try {
      await storageService.setCachedLevel(shownLevel);
      await storageService.setCachedXp(supabaseXp ?? localXp);
    } catch (_) {}

    _stats = _stats.copyWith(
      masteredSignsCount: masteredCount ?? _stats.masteredSignsCount,
      totalXp: supabaseXp ?? localXp,
      level: shownLevel,
      // weekRank adalah label "Level X" di kartu XP Profil: sebelumnya
      // nilainya tidak pernah diperbarui dari 'Level 1' awal, sementara
      // avatar memakai stats.level yang sudah benar — di 150 XP avatar
      // tertulis "Lv. 2" tapi kartu XP masih "Level 1". Satu sumber:
      // level yang sama dengan yang ditampilkan avatar.
      weekRank: 'Level $shownLevel',
      tier: shownTierInfo['tier']!,
      honorTitle: shownTierInfo['honorTitle']!,
      cameraAccuracy: cameraAcc,
      movementAccuracyPercentage: movementAcc,
      masteryTierLabel: masteryLabel,
      streakDays: shownStreak,
      streakRecord: 'Rekor $bestStreak hr',
      weeklyStudyDuration: weeklyStudyDuration,
      dailyTarget: dailyTarget,
      dailyTargetMet: dailyTargetMet,
      weeklyActivity: weeklyActivityList,
      streakBannerMotivation: shownStreak > 0
          ? 'Luar biasa! Kamu konsisten $shownStreak hari berturut-turut. Pertahankan semangatmu!'
          : 'Mulai belajar hari ini untuk memulai streak pertamamu.',
      allBadges: allBadgesList,
      badges: displayedBadges,
      bisindoMasteryPercentage: bisindo,
      fingerAlphabetPercentage: finger,
      dailySignPercentage: daily,
      deafConversationPercentage: deaf,
    );

    notifyListeners();
  }

  /// Mencatat waktu belajar dan menyegarkan statistik profil
  Future<void> recordStudySession(int durationSeconds,
      {int xpEarned = 0,
      int targetMinutes = DatabaseService.dailyTargetMinutes}) async {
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
        weekRank: 'Level $newLevel',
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
