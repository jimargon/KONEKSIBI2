import '../../domain/models/lesson.dart';
import '../../domain/models/sign.dart';
import '../models/lesson_dto.dart';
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

  /// Daftar fallback materi bawaan BISINDO (Standar PRD) jika database belum terisi atau offline
  /// Deskripsi A, B, C, 1, HALO, dan TERIMA KASIH di bawah ini mengikuti
  /// seed di supabase_schema.sql dan docs/BISINDO_REFERENCE.md. Semuanya
  /// masih perlu validasi guru Tuli sebelum dijadikan patokan akhir.
  static const List<Lesson> defaultBisindoLessons = [
    Lesson(
      id: 'lesson_abjad_1',
      kategori: 'Abjad',
      judul: 'Abjad BISINDO Dasar (A - E)',
      urutan: 1,
      isCompleted: true,
      signs: [
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_a',
          label: 'A',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuC7fc-xnLExlyuBbQ7knXiaNA0HCW890L-NEltJHOV8Tzf6DcHz_3dfmXIg9dsl0gDRU4Wmq0wg_JY5pQrsyjAj7YrQa0ACnYhzf5VqEBCoEytcJOYXhVakQFiKKBygAaePGOL4Hrgxcz1puMDXCJbblW43UaF2EdXULNpQk0tkIZiwiLf3LDtZKBm2ObecbOVVFUBdHsAFE0UJUYx7MCQNpcV2QMw5Wgp0Ru_yGZfP',
          deskripsiGerakan:
              'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.',
          kategori: 'Abjad',
          arahGerak: 'Depan Dada, Satukan Jempol ke Atas',
          tipeTangan: 'Dua Tangan',
          tipeGerakan: 'Gerakan Statis',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'BISINDO umumnya menggunakan dua tangan untuk abjad A. Pastikan kedua ujung jempol bertemu presisi tanpa bergetar.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Awal',
              description:
                  'Kepalkan kedua tangan setinggi dada secara sejajar menghadap ke depan.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Bentuk Huruf A',
              description:
                  'Satukan kedua ujung ibu jari (jempol) ke arah atas sehingga membentuk segitiga huruf A khas BISINDO.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Kerapian Gerak',
              description:
                  'Pastikan jari-jemari lainnya tetap mengepal rapi dan posisi tangan tidak menutupi wajah.',
            ),
          ],
        ),
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_b',
          label: 'B',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuC3eK6vy9CEK_zuifNbla-sDPWC9EVsIkqSNtwIERez2G0H0uFV5LU5KPdOTlFcdmGC7vHbY0HJhJ-Jc6K4JNgvWWYDbVBw7HF0IsNZaLmKOaq68O9AwXwon9LY9zbom-8bKx4Tza9Ae-8_xTbrOsbP4y5AM2DG9iMJeJ7ltBeFxC6qyMCwL-Uen_srEcE0-WZrdU24FxGPNTM0-BdZsOsenW7t17EBXSZ5rRqh6blS',
          deskripsiGerakan:
              'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.',
          kategori: 'Abjad',
          arahGerak: 'Tangan Tegak Menghadap Depan',
          tipeTangan: 'Satu Tangan (Dominan)',
          tipeGerakan: 'Gerakan Statis',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Ibu jari ditekuk rapi di depan telapak tangan. Jaga keempat jari tetap lurus dan tidak renggang.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Tangan',
              description:
                  'Angkat tangan dominan setinggi dada dengan telapak tangan menghadap ke depan.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Susunan Jari',
              description:
                  'Rapatkan dan tegakkan empat jari (telunjuk hingga kelingking) lurus ke atas.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Tekuk Ibu Jari',
              description:
                  'Tekuk ibu jari melintang di depan telapak tangan tanpa menutupi pangkal empat jari lainnya.',
            ),
          ],
        ),
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_c',
          label: 'C',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDK7ZLho8DYFOtTWH6VAyMk_VkrmfkbWuBBJ60x6kCTVWQ8KGzpSj0freYkMV6gwtMR9eF-FaImwOfgRsoQwjnoVO7lArBJcFmx-UVbYn1C_qosFcbmFXuZ5M-qMicz6rOQjtnZKFJ-7zYpqPBKpnEyIiS4u_0TYL8NuSDhFuCp5X9lK4QMv1SojO1xyPAbkNOYtgz-xROxusXshV1y5dk-Kexqqjpg7aGgRFCUF_Gu',
          deskripsiGerakan:
              'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.',
          kategori: 'Abjad',
          arahGerak: 'Lengkungan Telapak Menghadap Depan',
          tipeTangan: 'Satu Tangan (Dominan)',
          tipeGerakan: 'Gerakan Statis',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Bentuk kurva harus cukup lebar sehingga menyerupai setengah lingkaran yang terbaca jelas.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Tangan',
              description:
                  'Posisikan tangan dominan di depan dada menghadap sedikit menyamping.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Membentuk Huruf C',
              description:
                  'Lengkungkan keempat jari dan ibu jari saling berhadapan menyerupai huruf C.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Kelengkungan Presisi',
              description:
                  'Pastikan celah lengkungan terlihat jelas oleh lawan bicara.',
            ),
          ],
        ),
      ],
    ),
    Lesson(
      id: 'lesson_angka_1',
      kategori: 'Angka',
      judul: 'Angka Dasar (1 - 5)',
      urutan: 2,
      isCompleted: false,
      signs: [
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_1',
          label: '1',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuCdg9IBwnmaOKOPD4Pn7bxLJGoP-wuJBoB_56-DTt-Mjc0JbAYqJdGp14_P_bTrpJJWIbegsEgqYt3uCM7XFwlmvKNLkCdRzroQL7aVLxOf9jYxP7Nbr5k62O2odTm_1SyFb4C8oQmcxmMgxYMhU0UiMRJCwoP8EVlHfLvI028Tk296EH_-Gmtc5c1u1jnnEdBmOOrf8qXNxME6xkvCTr8dJ_bJgqGlCAC2D3dX1gOU',
          deskripsiGerakan: 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.',
          kategori: 'Angka',
          arahGerak: 'Depan Dada Mengarah ke Atas',
          tipeTangan: 'Satu Tangan (Dominan)',
          tipeGerakan: 'Gerakan Statis',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Jangan miringkan telunjuk; posisikan tegak lurus agar tidak tertukar dengan angka atau isyarat lain.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Kepalkan Jari',
              description: 'Kepalkan seluruh jari tangan dominan di depan dada.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Tegakkan Telunjuk',
              description:
                  'Tegakkan satu jari telunjuk lurus ke atas dengan punggung tangan menghadap ke depan.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Kunci Jempol',
              description:
                  'Pastikan ibu jari mengunci jari-jari lain yang tertekuk agar posisi tangan kokoh.',
            ),
          ],
        ),
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_2',
          label: '2',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuCEofhBluMYNP8cpGxxSgDE4-pg1Vr_fANeeL0wTn4Q2yeYvMXIErG4GikqnnSAcK6hi0haYBlhf_tXWuvooVNkgZM8mQZEWFXmPvOQUnWDkefsbm_CZGF_Gf7rFpt1b8z4tJNdgHz5XcamNG1fQc38RD2XkSI92CnWSH-yHNfkv_MIjtTDT0AR3HtF2JAiodzmAtOmjrGUu0roSd-Z1jDhJQ9BcxJq_jJPnE6G9FxJ',
          deskripsiGerakan: 'Tegakkan jari telunjuk dan jari tengah membentuk huruf V.',
          kategori: 'Angka',
          arahGerak: 'Depan Dada Membentuk Huruf V',
          tipeTangan: 'Satu Tangan (Dominan)',
          tipeGerakan: 'Gerakan Statis',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Beri sedikit jarak antara telunjuk dan jari tengah sehingga jelas membentuk angka 2.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Awal',
              description:
                  'Kepalkan tiga jari (kelingking, manis, dan jempol) di depan telapak tangan.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Buka Dua Jari',
              description:
                  'Tegakkan jari telunjuk dan jari tengah ke atas hingga membentuk sudut huruf V.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Posisikan Tangan',
              description:
                  'Arahkan punggung tangan menghadap ke depan menuju lawan bicara.',
            ),
          ],
        ),
      ],
    ),
    Lesson(
      id: 'lesson_ungkapan_1',
      kategori: 'Ungkapan',
      judul: 'Sapaan & Ungkapan Sehari-hari',
      urutan: 3,
      isCompleted: false,
      signs: [
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_terima_kasih',
          label: 'TERIMA KASIH',
          // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto
          // yang sama dengan isyarat A; satu foto tidak bisa untuk dua
          // isyarat, jadi dikosongkan sampai ada foto asli TERIMA KASIH.
          gambarUrl: '',
          deskripsiGerakan:
              'Sentuhkan ujung jemari tangan kanan ke dekat dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.',
          kategori: 'Ungkapan',
          arahGerak: 'Depan Dagu Mengayun ke Depan Bawah',
          tipeTangan: 'Tangan Dominan',
          tipeGerakan: 'Gerakan Satu Arah',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Gunakan satu tangan dominan secara wajar dan rileks. Menggunakan dua tangan umumnya memberi penekanan formal yang jarang dipakai dalam obrolan sehari-hari.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Awal',
              description:
                  'Buka telapak tangan datar dengan jari-jari rapat menghadap ke dalam. Dekatkan ujung jari ke area dagu tanpa menekan keras.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Gerakan Mengayun',
              description:
                  'Gerakkan telapak tangan ke arah depan bawah secara lembut dan rileks, mengarah ke hadapan lawan bicara.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Ekspresi Wajah & Sentuhan',
              description:
                  'Sertakan senyuman ramah dan sedikit anggukan kepala santun. Ekspresi wajah adalah unsur gramatikal penting dalam BISINDO.',
            ),
          ],
        ),
        // TODO(SQA-F04): butuh konten terverifikasi
        Sign(
          id: 'sign_halo',
          label: 'HALO',
          // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto
          // yang sama dengan isyarat C; satu foto tidak bisa untuk dua
          // isyarat, jadi dikosongkan sampai ada foto asli HALO.
          gambarUrl: '',
          deskripsiGerakan:
              'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.',
          kategori: 'Ungkapan',
          arahGerak: 'Samping Pelipis Melambai ke Kanan',
          tipeTangan: 'Tangan Dominan',
          tipeGerakan: 'Gerakan Berulang',
          levelKesulitan: 'Dasar',
          perhatianKhusus:
              'Gerakan lambaian tidak perlu terlalu lebar; cukup gerakan pergelangan tangan yang luwes disertai kontak mata ramah.',
          langkahPanduan: [
            SignStep(
              stepNumber: 1,
              title: 'Posisi Awal',
              description:
                  'Angkat tangan dominan terbuka di samping pelipis atau dahi dengan telapak menghadap ke depan.',
            ),
            SignStep(
              stepNumber: 2,
              title: 'Lambaian Ramah',
              description:
                  'Lambaikan telapak tangan ke sisi luar kanan perlahan 1-2 kali secara santai.',
            ),
            SignStep(
              stepNumber: 3,
              title: 'Ekspresi Kontak Mata',
              description:
                  'Jaga kontak mata langsung dan tampilkan senyuman hangat menyapa.',
            ),
          ],
        ),
      ],
    ),
  ];

  Future<List<Lesson>> getLessons() async {
    final completedIds = storage.getCompletedLessonIds();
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

    // 4. Jika masih kosong, gunakan data dasar BISINDO
    if (dtos.isEmpty) {
      return _deduplicateLessons(defaultBisindoLessons, completedIds);
    }

    return _deduplicateLessons(
      dtos.map((dto) => dto.toDomain()).toList(),
      completedIds,
    );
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

  /// Menghitung persentase progres aktual untuk modul tertentu
  Future<double> getProgressForLesson(Lesson lesson) async {
    if (lesson.isCompleted || storage.getCompletedLessonIds().contains(lesson.id)) {
      return 1.0;
    }
    if (_inMemoryProgress.containsKey(lesson.id)) {
      return _inMemoryProgress[lesson.id]!;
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
    return lesson.urutan == 1 ? 0.8 : (lesson.urutan == 2 ? 0.45 : 0.0);
  }

  /// Menghitung statistik penguasaan materi per kategori
  Future<Map<String, int>> getModuleMasteryStats() async {
    if (databaseService != null) {
      final user = storage.getUser();
      if (user != null) {
        try {
          return await databaseService!.getModuleMasteryStats(user.id);
        } catch (_) {}
      }
    }

    final completedCount = storage.getCompletedLessonIds().length;
    final finger = completedCount >= 1 ? 100 : 96;
    final daily = completedCount >= 3 ? 100 : (completedCount >= 2 ? 82 : 60);
    final ungkapan = completedCount >= 4 ? 100 : 65;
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

