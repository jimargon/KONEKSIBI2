import '../../domain/models/lesson.dart';
import '../../domain/models/sign.dart';
import '../models/lesson_dto.dart';
import '../models/sign_dto.dart';
import '../services/api_client.dart';
import '../services/database_service.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

/// Repository untuk materi pelajaran BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth dengan sinkronisasi Supabase / MockAPI & offline cache.
class LessonRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;
  final DatabaseService? databaseService;

  final Map<String, double> _inMemoryProgress = {};

  LessonRepository({
    this.supabaseService,
    required this.apiClient,
    required this.storage,
    this.databaseService,
  });

  /// TIDAK ADA lagi materi bawaan (hardcoded) di sini.
  /// Semua pelajaran dibaca dari tabel lessons + signs di Supabase
  /// (proyek isyarat_app). Kalau database kosong atau offline dan tidak
  /// ada cache, daftar pelajaran kosong — jangan tampilkan materi palsu.
  /// Deskripsi tiap isyarat ada di database dan masih perlu validasi
  /// guru Tuli / GERKATIN sebelum dijadikan patokan akhir.

  Future<List<Lesson>> getLessons() async {
    // Modul yang selesai di database (user_progress.selesai) juga
    // dihitung selesai, supaya persen penguasaan di Profil dan kartu
    // modul ikut naik setelah kuis 5/5 — bukan cuma yang selesai
    // lewat tombol "Tandai Selesai" di perangkat ini.
    final supabaseDone = <String>{};
    if (supabaseService != null) {
      try {
        final progressMap = await supabaseService!.getUserProgress();
        progressMap.forEach((lessonId, row) {
          if (row['selesai'] == true) supabaseDone.add(lessonId);
        });
      } catch (_) {}
    }
    final completedIds = {
      ...storage.getCompletedLessonIds(),
      ...supabaseDone,
    };
    List<LessonDto> dtos = [];

    // 1. Coba ambil dari Supabase
    if (supabaseService != null) {
      try {
        dtos = await supabaseService!.getLessons();
      } catch (_) {}
    }

    // 2. Coba ambil dari ApiClient jika Supabase belum terisi
    if (dtos.isEmpty) {
      try {
        dtos = await apiClient.getLessons();
      } catch (_) {}
    }

    // 3. Fallback ke cache lokal
    if (dtos.isEmpty) {
      final cached = storage.getCachedLessons();
      if (cached != null && cached.isNotEmpty) {
        dtos = cached;
      }
    }

    // 4. Jika masih kosong, kembalikan daftar kosong — jangan pakai
    // materi bawaan. Pelajaran yang belum ada di database disembunyikan.
    if (dtos.isEmpty) {
      return [];
    }

    final lessons = await _enrichLessonSigns(
      dtos.map((dto) => dto.toDomain()).toList(),
    );
    // Baris lesson "Kuis Harian" hanya target foreign key untuk
    // hasil kuis harian (quiz_results.lesson_id) — bukan modul, jadi
    // jangan tampilkan sebagai kartu modul di Belajar.
    final modules = lessons
        .where((l) => l.kategori.toLowerCase() != 'kuis harian')
        .toList();
    return _deduplicateLessons(_sortSignsByLabel(modules), completedIds);
  }

  /// Urutkan isyarat di dalam tiap modul berdasarkan label (huruf A–Z,
  /// lalu angka 0–9, lalu sapaan alfabetis). Sebelumnya urutan isyarat
  /// tidak ditentukan di mana pun: embed signs(*) di Supabase tidak punya
  /// ORDER BY dan PK signs adalah UUID acak, jadi isyarat pertama modul
  /// mana pun bisa apa saja tiap kali dimuat (pernah '0' jadi isyarat
  /// pertama modul Abjad). Pengurutan di sini tidak memindahkan isyarat
  /// antar modul — hanya menertibkan urutan di dalam modulnya sendiri.
  static List<Lesson> _sortSignsByLabel(List<Lesson> lessons) {
    int compareLabels(String a, String b) {
      final la = a.trim().toLowerCase();
      final lb = b.trim().toLowerCase();
      final aIsDigit =
          la.isNotEmpty && la.codeUnitAt(0) >= 48 && la.codeUnitAt(0) <= 57;
      final bIsDigit =
          lb.isNotEmpty && lb.codeUnitAt(0) >= 48 && lb.codeUnitAt(0) <= 57;
      if (aIsDigit != bIsDigit) return aIsDigit ? 1 : -1;
      return la.compareTo(lb);
    }

    return lessons.map((lesson) {
      final sorted = [...lesson.signs]
        ..sort((x, y) => compareLabels(x.label, y.label));
      return lesson.copyWith(signs: sorted);
    }).toList();
  }

  /// Menyamakan data isyarat pelajaran dengan tabel signs (sumber yang sama
  /// dengan Kamus). Sebelumnya pelajaran "1" menulis "Video belum tersedia"
  /// padahal entri Kamus "1" punya video — keduanya harus membaca video_url
  /// yang sama. Isyarat yang memang belum punya media di tabel tetap
  /// kosong dan ditampilkan jujur di UI; jangan karang isinya.
  /// Kalau enrichment gagal, pelajaran tetap dipakai apa adanya.
  Future<List<Lesson>> _enrichLessonSigns(List<Lesson> lessons) async {
    try {
      if (supabaseService == null) return lessons;
      final signs = await supabaseService!.getSigns();
      if (signs.isEmpty) return lessons;
      final byLabel = <String, SignDto>{
        for (final s in signs) s.label.trim().toUpperCase(): s,
      };
      return lessons.map((lesson) {
        var changed = false;
        final enrichedSigns = lesson.signs.map((sign) {
          final table = byLabel[sign.label.trim().toUpperCase()];
          if (table == null) return sign;
          final videoUrl = (sign.videoUrl ?? '').isEmpty
              ? table.videoUrl
              : sign.videoUrl;
          final gambarUrl =
              sign.gambarUrl.isEmpty ? table.gambarUrl : sign.gambarUrl;
          var description = sign.deskripsiGerakan;
          final tableDescription = table.deskripsiGerakan;
          if ((description.isEmpty ||
                  description.startsWith('Perlu validasi')) &&
              tableDescription.isNotEmpty &&
              !tableDescription.startsWith('Perlu validasi')) {
            description = tableDescription;
          }
          if (videoUrl == sign.videoUrl &&
              gambarUrl == sign.gambarUrl &&
              description == sign.deskripsiGerakan) {
            return sign;
          }
          changed = true;
          return Sign(
            id: sign.id,
            label: sign.label,
            gambarUrl: gambarUrl,
            deskripsiGerakan: description,
            kategori: sign.kategori,
            arahGerak: sign.arahGerak,
            langkahPanduan: sign.langkahPanduan,
            perhatianKhusus: sign.perhatianKhusus,
            tipeTangan: sign.tipeTangan,
            tipeGerakan: sign.tipeGerakan,
            levelKesulitan: sign.levelKesulitan,
            dialek: sign.dialek,
            videoUrl: videoUrl,
            contohKalimat: sign.contohKalimat,
          );
        }).toList();
        return changed ? lesson.copyWith(signs: enrichedSigns) : lesson;
      }).toList();
    } catch (_) {
      return lessons;
    }
  }

  /// Kunci identitas pelajaran untuk dedup. Id saja tidak cukup: pelajaran
  /// yang sama bisa datang dari dua sumber dengan id berbeda (seed Supabase
  /// memakai UUID seperti 22222222-..., data bawaan memakai lesson_angka_1)
  /// dan judul yang sama. Tanpa kunci ini, kartu "Angka Dasar" dan "Sapaan"
  /// tampil dua kali di daftar Belajar.
  static String _lessonDedupKey(Lesson lesson) {
    final title = lesson.judul
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .trim();
    return '${lesson.kategori.toLowerCase().trim()}|$title';
  }

  static List<Lesson> _deduplicateLessons(
    List<Lesson> lessons,
    Set<String> completedIds,
  ) {
    final seenIds = <String>{};
    final seenKeys = <String>{};
    final uniqueLessons = <Lesson>[];
    for (final lesson in lessons) {
      if (!seenIds.add(lesson.id)) continue;
      if (!seenKeys.add(_lessonDedupKey(lesson))) continue;
      final isDone =
          completedIds.contains(lesson.id) || lesson.isCompleted;
      uniqueLessons.add(lesson.copyWith(isCompleted: isDone));
    }
    return uniqueLessons;
  }

  /// Hapus progres modul yang di-cache di memori, supaya pemanggilan
  /// getProgressForLesson berikutnya membaca ulang dari Supabase.
  /// Dipanggil setelah kuis menyimpan progres baru — tanpa ini, kartu
  /// modul tetap menampilkan persen lama sampai aplikasi dibuka ulang.
  void invalidateProgress(String lessonId) {
    _inMemoryProgress.remove(lessonId);
  }

  Future<Lesson?> getLessonById(String id) async {
    final list = await getLessons();
    try {
      return list.firstWhere((l) => l.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> markLessonCompleted(String lessonId) async {
    await storage.markLessonCompleted(lessonId);
    _inMemoryProgress[lessonId] = 1.0;
    if (supabaseService != null) {
      try {
        await supabaseService!.saveUserProgress(
          lessonId: lessonId,
          persen: 100,
          selesai: true,
        );
        await supabaseService!.recordStudyDay();
        await supabaseService!.awardBadge('Langkah Perdana');
        await supabaseService!.awardBadge('Modul Pertama Selesai');
      } catch (_) {}
    }
    if (databaseService != null) {
      final user = storage.getUser();
      try {
        await databaseService!.saveLessonProgress(
          userId: user?.id ?? 'default_user',
          lessonId: lessonId,
          lastSignIndex: 5,
          isCompleted: true,
        );
      } catch (_) {}
    }
  }

  /// Menyimpan progres per isyarat dalam modul ke SQLite dan memori
  Future<void> saveLessonProgress({
    required String lessonId,
    required int lastSignIndex,
    required int totalSigns,
    required bool isCompleted,
  }) async {
    final progress = isCompleted
        ? 1.0
        : (totalSigns > 0 ? ((lastSignIndex + 1) / totalSigns).clamp(0.0, 1.0) : 0.0);
    _inMemoryProgress[lessonId] = progress;
    if (isCompleted) {
      await storage.markLessonCompleted(lessonId);
    }
    if (supabaseService != null) {
      try {
        await supabaseService!.saveUserProgress(
          lessonId: lessonId,
          persen: (progress * 100).round(),
          selesai: isCompleted,
        );
        if (isCompleted) {
          await supabaseService!.recordStudyDay();
          await supabaseService!.awardBadge('Modul Pertama Selesai');
        }
      } catch (_) {}
    }
    if (databaseService != null) {
      final user = storage.getUser();
      try {
        await databaseService!.saveLessonProgress(
          userId: user?.id ?? 'default_user',
          lessonId: lessonId,
          lastSignIndex: lastSignIndex,
          isCompleted: isCompleted,
        );
      } catch (_) {}
    }
  }

  /// Menghitung persentase progres aktual untuk modul tertentu.
  /// Jujur: 0 kalau belum ada progres yang tersimpan — sebelumnya
  /// modul pertama selalu tampil 80% dan modul kedua 45% walau belum
  /// pernah dipelajari.
  Future<double> getProgressForLesson(Lesson lesson) async {
    if (lesson.isCompleted || storage.getCompletedLessonIds().contains(lesson.id)) {
      return 1.0;
    }
    if (_inMemoryProgress.containsKey(lesson.id)) {
      return _inMemoryProgress[lesson.id]!;
    }
    if (supabaseService != null) {
      try {
        final progressMap = await supabaseService!.getUserProgress();
        final row = progressMap[lesson.id];
        if (row != null) {
          final persen = (row['persen'] as num?)?.toDouble() ?? 0.0;
          final ratio = (persen / 100).clamp(0.0, 1.0);
          _inMemoryProgress[lesson.id] = ratio;
          return ratio;
        }
      } catch (_) {}
    }
    if (databaseService != null) {
      final user = storage.getUser();
      if (user != null) {
        try {
          final progressMap = await databaseService!.getLessonProgressMap(user.id);
          final progressData = progressMap[lesson.id];
          if (progressData != null) {
            final isDone = progressData['isCompleted'] == true;
            if (isDone) return 1.0;
            final lastIdx = (progressData['lastSignIndex'] as int?) ?? 0;
            final total = lesson.signs.isNotEmpty ? lesson.signs.length : 5;
            final ratio = ((lastIdx + 1) / total).clamp(0.0, 1.0);
            _inMemoryProgress[lesson.id] = ratio;
            return ratio;
          }
        } catch (_) {}
      }
    }
    return 0.0;
  }

  /// Menghitung statistik penguasaan materi per kategori dari modul
  /// yang benar-benar selesai. 0% kalau belum ada modul yang selesai —
  /// sebelumnya selalu tampil 96/82/65 walau belum belajar apa-apa.
  Future<Map<String, int>> getModuleMasteryStats() async {
    final lessons = await getLessons();
    if (lessons.isEmpty) {
      return {
        'bisindoMasteryPercentage': 0,
        'fingerAlphabetPercentage': 0,
        'dailySignPercentage': 0,
        'deafConversationPercentage': 0,
      };
    }
    int done(String kategori) {
      final list = lessons.where((l) => l.kategori.toLowerCase() == kategori).toList();
      if (list.isEmpty) return 0;
      final doneCount = list.where((l) => l.isCompleted).length;
      return ((doneCount / list.length) * 100).round();
    }

    final finger = done('abjad');
    final daily = done('angka');
    final ungkapan = done('percakapan');
    final bisindo = ((finger + daily + ungkapan) / 3).round();

    return {
      'bisindoMasteryPercentage': bisindo,
      'fingerAlphabetPercentage': finger,
      'dailySignPercentage': daily,
      'deafConversationPercentage': ungkapan,
    };
  }

  Set<String> getCompletedLessonIds() {
    return storage.getCompletedLessonIds();
  }
}

