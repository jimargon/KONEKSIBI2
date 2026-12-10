import 'package:flutter/material.dart';
import '../../../../data/repositories/lesson_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../data/services/database_service.dart';
import '../../../../data/services/profile_sync.dart';
import '../../../../domain/models/lesson.dart';

class LessonListViewModel extends ChangeNotifier {
  final LessonRepository lessonRepository;
  final UserRepository userRepository;

  LessonListViewModel({
    required this.lessonRepository,
    required this.userRepository,
  }) {
    // Belajar hidup di IndexedStack dan tidak dibuat ulang saat pindah
    // tab: dengarkan sinyal perubahan progres supaya persen modul dan
    // streak dimuat ulang dari Supabase setelah kuis selesai.
    ProfileSync.version.addListener(_onProfileChanged);
    // Sinyal ringan waktu belajar: cukup muat ulang menit hari ini, tanpa
    // memuat ulang semua pelajaran (fetchLessons penuh membuat tab Belajar
    // berkedip dengan spinner loading).
    ProfileSync.studyTimeVersion.addListener(_onStudyTimeChanged);
  }

  void _onStudyTimeChanged() {
    if (_isLoading) return;
    _loadTodayStudyMinutes();
  }

  /// Memuat ulang menit belajar hari ini saja (dari sumber yang sama dengan
  /// Profil), supaya "Target Harian" naik bersamaan dengan "Waktu Belajar".
  /// Memuat pengerjaan kuis harian hari ini (kalau ada): hasil
  /// terbaru hari ini dari quiz_results. Dipanggil di fetchLessons
  /// (dan ikut terpicu lagi saat ProfileSync memberi tahu ada kuis
  /// selesai), supaya kartu kuis harian langsung menampilkan status
  /// "Sudah selesai hari ini" begitu kuis selesai, tanpa reload.
  Future<void> _loadDailyQuizToday() async {
    _dailyQuizTodayScore = null;
    _dailyQuizTodayTotal = null;
    try {
      final supabase = lessonRepository.supabaseService;
      if (supabase == null) return;
      final results = await supabase.getQuizResults();
      final now = DateTime.now();
      for (final r in results) {
        // Kuis harian dikenali dari quiz_id (lihat SupabaseService:
        // lesson_id hasil kuis harian adalah UUID baris lesson
        // "Kuis Harian", quiz_id-nya 'daily_quiz_1'). Cek lessonId
        // juga dipertahankan untuk baris lama (kalau ada).
        if (r.quizId != 'daily_quiz_1' && r.lessonId != 'daily_quiz_1') {
          continue;
        }
        final when = DateTime.tryParse(r.waktu);
        if (when == null) continue;
        final local = when.toLocal();
        if (local.year == now.year &&
            local.month == now.month &&
            local.day == now.day) {
          // results sudah urut terbaru dulu: yang pertama ketemu
          // hari ini adalah pengerjaan hari ini.
          _dailyQuizTodayScore = r.skor;
          _dailyQuizTodayTotal = r.totalSoal;
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> _loadTodayStudyMinutes() async {
    try {
      final userId = lessonRepository.supabaseService?.currentAuthUser?.id;
      if (userId != null) {
        final stats = await userRepository.getWeeklyStudyStats(userId);
        final todaySeconds = stats['todayDurationSeconds'];
        if (todaySeconds is num) {
          _todayStudyMinutes = todaySeconds.toInt() ~/ 60;
        } else {
          final activity = stats['weeklyActivity'] as List?;
          if (activity != null) {
            for (final day in activity) {
              if (day is Map && day['isToday'] == true) {
                _todayStudyMinutes =
                    ((day['durationSeconds'] as num?)?.toInt() ?? 0) ~/ 60;
                break;
              }
            }
          }
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  void _onProfileChanged() {
    if (_isLoading) {
      _pendingRefresh = true;
      return;
    }
    fetchLessons();
  }

  bool _pendingRefresh = false;

  @override
  void dispose() {
    ProfileSync.version.removeListener(_onProfileChanged);
    ProfileSync.studyTimeVersion.removeListener(_onStudyTimeChanged);
    super.dispose();
  }

  /// Streak dari Supabase (satu sumber kebenaran dengan Profil).
  /// 0 dan belum dimuat di awal; dimuat bersama daftar pelajaran.
  int _streakDays = 0;
  bool _streakLoaded = false;
  int get streakDays => _streakDays;
  bool get streakLoaded => _streakLoaded;

  /// Menit belajar HARI INI (dari SQLite, sumber yang sama dengan
  /// Profil) untuk kartu "Target Harian" di Beranda. 0 sebelum
  /// dimuat / kalau belum ada belajar hari ini.
  int _todayStudyMinutes = 0;
  int get todayStudyMinutes => _todayStudyMinutes;

  /// Kuis harian HARI INI sudah dikerjakan atau belum (ronde 8) —
  /// untuk status jujur di kartu kuis harian ("Sudah selesai hari
  /// ini • Skor X/Y", tombol jadi "Latihan Lagi"). Diambil dari
  /// quiz_results (lessonId 'daily_quiz_1' dengan tanggal hari ini).
  /// null = belum dikerjakan hari ini (atau belum dimuat).
  int? _dailyQuizTodayScore;
  int? _dailyQuizTodayTotal;
  int? get dailyQuizTodayScore => _dailyQuizTodayScore;
  int? get dailyQuizTodayTotal => _dailyQuizTodayTotal;
  bool get hasDoneDailyQuizToday => _dailyQuizTodayScore != null;

  /// True kalau menit hari ini + status kuis harian sudah dimuat sekali
  /// dari Supabase. Sebelum itu, Beranda JANGAN menampilkan nilai awal
  /// (0/15, "Mulai Kuis Sekarang") — sesaat setelah reload, nilai awal
  /// itu sempat tampil beberapa detik sebelum data tiba dan terlihat
  /// seperti ke-reset, padahal datanya tidak hilang. Sama polanya dengan
  /// streakLoaded untuk pill streak di atas. (Ronde 11.)
  bool _headerLoaded = false;
  bool get headerLoaded => _headerLoaded;

  /// Target harian (menit) — satu nilai dengan Profil, lihat
  /// DatabaseService.dailyTargetMinutes (15 menit).
  int get dailyTargetMinutes => DatabaseService.dailyTargetMinutes;

  List<Lesson> _lessons = [];
  List<Lesson> get lessons => _lessons;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String _selectedCategory = 'Semua';
  String get selectedCategory => _selectedCategory;

  // Hanya kategori yang benar-benar ada di database: modul Abjad dan
  // Angka masuk 'Dasar', modul Sapaan masuk 'Sapaan'. Filter 'Harian'
  // dan 'Ungkapan' dihapus karena tidak ada datanya (selalu 0 Topik).
  final List<String> categories = const ['Semua', 'Dasar', 'Sapaan'];

  List<Lesson> get filteredLessons {
    final list = _selectedCategory == 'Semua'
        ? _lessons
        : _lessons.where((l) {
            final cat = l.kategori.toLowerCase();
            final selected = _selectedCategory.toLowerCase();
            if (cat == selected) return true;
            if (selected == 'dasar' && (cat == 'abjad' || cat == 'angka')) return true;
            if (selected == 'sapaan' && cat == 'percakapan') return true;
            return false;
          }).toList();
    final seenIds = <String>{};
    final seenKeys = <String>{};
    return list.where((l) {
      // Id saja tidak cukup: pelajaran yang sama bisa datang dari dua
      // sumber dengan id berbeda tapi judul dan kategori sama.
      if (!seenIds.add(l.id)) return false;
      return seenKeys.add(_dedupKey(l));
    }).toList();
  }

  /// Kunci identitas pelajaran untuk dedup: kategori + judul yang
  /// dinormalisasi (huruf kecil, spasi dan jenis tanda hubung disamakan).
  static String _dedupKey(Lesson lesson) {
    final title = lesson.judul
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .trim();
    return '${lesson.kategori.toLowerCase().trim()}|$title';
  }

  int get totalCompleted => _lessons.where((l) => l.isCompleted).length;
  double get overallProgress => _lessons.isEmpty ? 0.0 : totalCompleted / _lessons.length;

  final Map<String, double> _progressMap = {};

  double getProgressForLesson(Lesson lesson) {
    if (lesson.isCompleted) return 1.0;
    if (_progressMap.containsKey(lesson.id)) {
      return _progressMap[lesson.id]!;
    }
    // Jujur: 0 kalau belum ada progres tersimpan. Sebelumnya modul
    // pertama selalu tampil 80% dan modul kedua 45%.
    return 0.0;
  }

  /// Pelajaran pertama yang BELUM selesai — untuk kartu "Lanjutkan"
  /// di Beranda. null kalau semua modul sudah selesai (kartunya
  /// disembunyikan). Sebelumnya kartu selalu menunjuk pelajaran
  /// pertama (Abjad) walau modul itu sudah 100% "Tuntas".
  Lesson? get activeLesson {
    for (final lesson in _lessons) {
      if (getProgressForLesson(lesson) < 1.0) return lesson;
    }
    return null;
  }

  double get activeLessonProgress {
    final lesson = activeLesson;
    if (lesson == null) return 1.0;
    return getProgressForLesson(lesson);
  }

  Future<void> fetchLessons() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await lessonRepository.getLessons();
      final seenIds = <String>{};
      final seenKeys = <String>{};
      _lessons = fetched.where((l) {
        if (!seenIds.add(l.id)) return false;
        return seenKeys.add(_dedupKey(l));
      }).toList();

      for (final l in _lessons) {
        _progressMap[l.id] = await lessonRepository.getProgressForLesson(l);
      }

      try {
        final profile =
            await lessonRepository.supabaseService?.getProfile();
        if (profile != null) {
          _streakDays =
              int.tryParse(profile['streak']?.toString() ?? '0') ?? 0;
          _streakLoaded = true;
        }
      } catch (_) {}

      // Menit belajar hari ini untuk kartu "Target Harian": sumber
      // yang sama dengan Profil (UserRepository.getWeeklyStudyStats,
      // SQLite study_sessions di HP, memori sesi di Web). Jalur utama:
      // 'todayDurationSeconds' yang dikembalikan kedua jalur itu.
      // Sebelumnya hanya dibaca dari entri weeklyActivity dengan
      // isToday == true — tapi fallback Web mengembalikan semua hari
      // dengan isToday: false dan durationSeconds: 0, sehingga kartu
      // ini selalu tampil 0 menit walau Profil sudah mencatat 1-2
      // menit dari memori yang sama.
      await _loadTodayStudyMinutes();
      await _loadDailyQuizToday();
      // Menit hari ini + status kuis harian sudah dimuat: Beranda boleh
      // menampilkan angkanya (lihat headerLoaded).
      _headerLoaded = true;

      _isLoading = false;
      notifyListeners();
      if (_pendingRefresh) {
        _pendingRefresh = false;
        fetchLessons();
      }
    } catch (e) {
      _isLoading = false;
      // Gagal memuat: jangan biarkan Beranda menampilkan "Memuat…"
      // selamanya — tampilkan nilai awal seperti sebelumnya.
      _headerLoaded = true;
      _errorMessage = 'Gagal memuat materi: ${e.toString()}';
      notifyListeners();
    }
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }
}

