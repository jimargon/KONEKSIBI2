import '../../domain/models/lesson.dart';
import '../../domain/models/sign.dart';
import '../models/lesson_dto.dart';
import '../models/sign_dto.dart';
import '../services/api_client.dart';
import '../services/database_service.dart';
import '../services/local_storage_service.dart';
import '../services/profile_sync.dart';
import '../services/supabase_service.dart';

/// Repository untuk materi pelajaran BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth dengan sinkronisasi Supabase / MockAPI & offline cache.
class LessonRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;
  final DatabaseService? databaseService;

  // Cache id isyarat yang ditandai selesai (progres per isyarat,
  // 17 Desember 2026) + pemilik cache-nya. Pemilik dicatat supaya
  // ganti akun di sesi aplikasi yang sama tidak mewarisi progres
  // akun sebelumnya.
  Set<String>? _completedSignIdsCache;
  String? _completedSignIdsOwner;

  // Modul lama yang berstatus selesai di user_progress sebelum ada
  // progres per isyarat. Dipakai hanya selama baris per isyaratnya
  // belum ada (SQL backfill belum di-run); begitu isyarat modul itu
  // ditandai/dibatalkan, hitungan per isyarat yang berlaku.
  Set<String> _legacyCompletedLessonIds = {};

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
    // Progres per isyarat (17 Desember 2026): modul dihitung selesai
    // hanya kalau SEMUA isyaratnya ditandai selesai. Status selesai
    // lama di user_progress tetap dihormati selama baris per
    // isyaratnya belum ada (backfill SQL belum di-run), supaya
    // progres lama tidak tiba-tiba hilang.
    final completedSignIds = await getCompletedSignIds();
    final legacyDone = <String>{...storage.getCompletedLessonIds()};
    if (supabaseService != null) {
      try {
        final progressMap = await supabaseService!.getUserProgress();
        progressMap.forEach((lessonId, row) {
          if (row['selesai'] == true) legacyDone.add(lessonId);
        });
      } catch (_) {}
    }
    _legacyCompletedLessonIds = legacyDone;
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
    return _deduplicateLessons(
      _sortSignsByLabel(modules),
      completedSignIds,
      legacyDone,
    );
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
    Set<String> completedSignIds,
    Set<String> legacyCompletedLessonIds,
  ) {
    final seenIds = <String>{};
    final seenKeys = <String>{};
    final uniqueLessons = <Lesson>[];
    for (final lesson in lessons) {
      if (!seenIds.add(lesson.id)) continue;
      if (!seenKeys.add(_lessonDedupKey(lesson))) continue;
      final doneCount =
          lesson.signs.where((s) => completedSignIds.contains(s.id)).length;
      final isDone = lesson.signs.isNotEmpty &&
          (doneCount == lesson.signs.length ||
              (doneCount == 0 &&
                  legacyCompletedLessonIds.contains(lesson.id)));
      uniqueLessons.add(lesson.copyWith(isCompleted: isDone));
    }
    return uniqueLessons;
  }

  /// Id isyarat yang ditandai selesai oleh pengguna login.
  /// Server (user_sign_progress) yang menang dan cache lokal per akun
  /// diselaraskan; kalau server tidak terjangkau / tabel belum ada,
  /// cache lokal dipakai apa adanya.
  Future<Set<String>> getCompletedSignIds() async {
    final owner = storage.getUser()?.id;
    if (_completedSignIdsCache != null &&
        _completedSignIdsOwner == owner) {
      return {..._completedSignIdsCache!};
    }
    var ids = storage.getCompletedSignIds();
    if (supabaseService != null) {
      try {
        ids = await supabaseService!.getCompletedSignIds();
        await storage.replaceCompletedSignIds(ids);
      } catch (_) {}
    }
    _completedSignIdsCache = {...ids};
    _completedSignIdsOwner = owner;
    return {...ids};
  }

  /// Hapus cache progres di memori, supaya pemanggilan berikutnya
  /// membaca ulang dari Supabase.
  void invalidateProgress(String lessonId) {
    _completedSignIdsCache = null;
    _completedSignIdsOwner = null;
  }

  Future<Lesson?> getLessonById(String id) async {
    final list = await getLessons();
    try {
      return list.firstWhere((l) => l.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Jumlah isyarat modul ini yang ditandai selesai.
  int _doneSignCount(Lesson lesson, Set<String> completedSignIds) {
    final done =
        lesson.signs.where((s) => completedSignIds.contains(s.id)).length;
    // Modul lama berstatus selesai tapi baris per isyaratnya belum
    // ada (backfill SQL belum di-run): hitung semua isyaratnya
    // selesai, jangan jatuhkan persennya ke 0.
    if (done == 0 && _legacyCompletedLessonIds.contains(lesson.id)) {
      return lesson.signs.length;
    }
    return done;
  }

  /// Tandai/batalkan satu isyarat selesai (toggle, 17 Desember 2026).
  /// Mengembalikan keadaan barunya (true = selesai). Persen modul =
  /// isyarat selesai / total isyarat modul; ringkasan turunan di
  /// user_progress ikut disinkronkan, dan semua layar diberi tahu
  /// lewat ProfileSync supaya persen langsung berubah tanpa muat
  /// ulang (sebelumnya Beranda/Profil tetap 0% sampai reload karena
  /// tombol lama tidak mengirim sinyal ini).
  Future<bool> toggleSignCompleted({
    required Lesson lesson,
    required Sign sign,
  }) async {
    final ids = await getCompletedSignIds();
    // Keadaan tampil saat ini: selesai kalau barisnya ada, atau modul
    // lama berstatus selesai penuh walau baris per isyaratnya belum
    // ada. Toggle membalik keadaan tampil itu.
    final currentlyDone = ids.contains(sign.id) ||
        (lesson.signs.isNotEmpty &&
            _doneSignCount(lesson, ids) == lesson.signs.length);
    final nowDone = !currentlyDone;
    await _setSignCompleted(lesson: lesson, sign: sign, selesai: nowDone);
    return nowDone;
  }

  /// Tandai satu isyarat selesai (tanpa toggle). Dipakai hasil
  /// latihan kamera yang lulus: isyarat yang dilatih yang selesai,
  /// bukan seluruh modul.
  Future<void> markSignCompleted({
    required Lesson lesson,
    required Sign sign,
  }) async {
    await _setSignCompleted(lesson: lesson, sign: sign, selesai: true);
  }

  Future<void> _setSignCompleted({
    required Lesson lesson,
    required Sign sign,
    required bool selesai,
  }) async {
    final ids = await getCompletedSignIds();

    // Modul lama berstatus selesai tapi belum ada baris per
    // isyaratnya: wujudkan dulu semua isyaratnya sebagai selesai,
    // baru terapkan perubahan ini — supaya membatalkan satu huruf
    // dari modul lama yang 100% menghasilkan 25/26, bukan 0/26.
    final legacyFull = lesson.signs.isNotEmpty &&
        _legacyCompletedLessonIds.contains(lesson.id) &&
        !lesson.signs.any((s) => ids.contains(s.id));
    if (legacyFull) {
      for (final s in lesson.signs) {
        ids.add(s.id);
        await storage.setSignCompleted(s.id, true);
        if (supabaseService != null) {
          try {
            await supabaseService!.setSignCompleted(
              signId: s.id,
              selesai: true,
            );
          } catch (_) {}
        }
      }
    }

    if (selesai) {
      ids.add(sign.id);
    } else {
      ids.remove(sign.id);
    }
    _completedSignIdsCache = {...ids};
    _completedSignIdsOwner = storage.getUser()?.id;
    await storage.setSignCompleted(sign.id, selesai);
    if (supabaseService != null) {
      try {
        await supabaseService!.setSignCompleted(
          signId: sign.id,
          selesai: selesai,
        );
      } catch (_) {
        // Cache lokal sudah benar; server menyusul saat sinkronisasi
        // berikutnya. Kegagalan di sini tidak boleh membatalkan
        // tanda yang baru saja dilihat pengguna.
      }
    }

    // Sinkronkan ringkasan turunan user_progress + cache modul
    // selesai, supaya semua pembaca lama tetap konsisten.
    final total = lesson.signs.length;
    final doneCount =
        lesson.signs.where((s) => ids.contains(s.id)).length;
    final persen = total > 0 ? ((doneCount / total) * 100).round() : 0;
    final moduleDone = total > 0 && doneCount == total;
    if (moduleDone) {
      _legacyCompletedLessonIds.add(lesson.id);
      await storage.markLessonCompleted(lesson.id);
    } else {
      _legacyCompletedLessonIds.remove(lesson.id);
      await storage.removeCompletedLessonId(lesson.id);
    }
    if (supabaseService != null) {
      try {
        await supabaseService!.saveUserProgress(
          lessonId: lesson.id,
          persen: persen,
          selesai: moduleDone,
        );
      } catch (_) {}
    }
    ProfileSync.notifyChanged();
  }

  /// Persentase progres modul dari isyarat yang ditandai selesai:
  /// selesai / total isyarat modul (A selesai dari 26 = 1/26).
  /// Jujur: 0 kalau belum ada isyarat yang ditandai.
  Future<double> getProgressForLesson(Lesson lesson) async {
    if (lesson.signs.isEmpty) return 0.0;
    final ids = await getCompletedSignIds();
    return (_doneSignCount(lesson, ids) / lesson.signs.length)
        .clamp(0.0, 1.0);
  }

  /// Menghitung statistik penguasaan materi per kategori dari
  /// isyarat yang ditandai selesai. 0% kalau belum ada yang selesai —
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
    // Per isyarat (17 Desember 2026): persen kategori = isyarat
    // selesai / total isyarat kategori itu, dibulatkan. Huruf A
    // selesai dari 26 = 4% Alfabet, bukan langsung 100%.
    final completedSignIds = await getCompletedSignIds();
    int done(String kategori) {
      final list = lessons.where((l) => l.kategori.toLowerCase() == kategori).toList();
      final total = list.fold<int>(0, (sum, l) => sum + l.signs.length);
      if (total == 0) return 0;
      final doneCount = list.fold<int>(
        0,
        (sum, l) => sum + _doneSignCount(l, completedSignIds),
      );
      return ((doneCount / total) * 100).round();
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

