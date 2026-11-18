import '../../domain/models/lesson.dart';
import '../../domain/models/sign.dart';
import '../models/lesson_dto.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

/// Repository untuk materi pelajaran BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth dengan sinkronisasi Supabase / MockAPI & offline cache.
class LessonRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;

  LessonRepository({
    this.supabaseService,
    required this.apiClient,
    required this.storage,
  });

  /// Daftar fallback materi bawaan BISINDO (Standar PRD) jika database belum terisi atau offline
  static const List<Lesson> defaultBisindoLessons = [
    Lesson(
      id: 'lesson_abjad_1',
      kategori: 'Abjad',
      judul: 'Abjad Jari (A – E)',
      urutan: 1,
      isCompleted: true,
      signs: [
        Sign(
          id: 'sign_a',
          label: 'A',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuC7fc-xnLExlyuBbQ7knXiaNA0HCW890L-NEltJHOV8Tzf6DcHz_3dfmXIg9dsl0gDRU4Wmq0wg_JY5pQrsyjAj7YrQa0ACnYhzf5VqEBCoEytcJOYXhVakQFiKKBygAaePGOL4Hrgxcz1puMDXCJbblW43UaF2EdXULNpQk0tkIZiwiLf3LDtZKBm2ObecbOVVFUBdHsAFE0UJUYx7MCQNpcV2QMw5Wgp0Ru_yGZfP',
          deskripsiGerakan:
              'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.',
          kategori: 'Abjad',
        ),
        Sign(
          id: 'sign_b',
          label: 'B',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuC3eK6vy9CEK_zuifNbla-sDPWC9EVsIkqSNtwIERez2G0H0uFV5LU5KPdOTlFcdmGC7vHbY0HJhJ-Jc6K4JNgvWWYDbVBw7HF0IsNZaLmKOaq68O9AwXwon9LY9zbom-8bKx4Tza9Ae-8_xTbrOsbP4y5AM2DG9iMJeJ7ltBeFxC6qyMCwL-Uen_srEcE0-WZrdU24FxGPNTM0-BdZsOsenW7t17EBXSZ5rRqh6blS',
          deskripsiGerakan:
              'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.',
          kategori: 'Abjad',
        ),
        Sign(
          id: 'sign_c',
          label: 'C',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDK7ZLho8DYFOtTWH6VAyMk_VkrmfkbWuBBJ60x6kCTVWQ8KGzpSj0freYkMV6gwtMR9eF-FaImwOfgRsoQwjnoVO7lArBJcFmx-UVbYn1C_qosFcbmFXuZ5M-qMicz6rOQjtnZKFJ-7zYpqPBKpnEyIiS4u_0TYL8NuSDhFuCp5X9lK4QMv1SojO1xyPAbkNOYtgz-xROxusXshV1y5dk-Kexqqjpg7aGgRFCUF_Gu',
          deskripsiGerakan:
              'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.',
          kategori: 'Abjad',
        ),
      ],
    ),
    Lesson(
      id: 'lesson_angka_1',
      kategori: 'Angka',
      judul: 'Angka & Berhitung (1 – 5)',
      urutan: 2,
      isCompleted: false,
      signs: [
        Sign(
          id: 'sign_1',
          label: '1',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuCdg9IBwnmaOKOPD4Pn7bxLJGoP-wuJBoB_56-DTt-Mjc0JbAYqJdGp14_P_bTrpJJWIbegsEgqYt3uCM7XFwlmvKNLkCdRzroQL7aVLxOf9jYxP7Nbr5k62O2odTm_1SyFb4C8oQmcxmMgxYMhU0UiMRJCwoP8EVlHfLvI028Tk296EH_-Gmtc5c1u1jnnEdBmOOrf8qXNxME6xkvCTr8dJ_bJgqGlCAC2D3dX1gOU',
          deskripsiGerakan: 'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.',
          kategori: 'Angka',
        ),
        Sign(
          id: 'sign_2',
          label: '2',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuCEofhBluMYNP8cpGxxSgDE4-pg1Vr_fANeeL0wTn4Q2yeYvMXIErG4GikqnnSAcK6hi0haYBlhf_tXWuvooVNkgZM8mQZEWFXmPvOQUnWDkefsbm_CZGF_Gf7rFpt1b8z4tJNdgHz5XcamNG1fQc38RD2XkSI92CnWSH-yHNfkv_MIjtTDT0AR3HtF2JAiodzmAtOmjrGUu0roSd-Z1jDhJQ9BcxJq_jJPnE6G9FxJ',
          deskripsiGerakan: 'Tegakkan jari telunjuk dan jari tengah membentuk huruf V.',
          kategori: 'Angka',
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
        Sign(
          id: 'sign_terima_kasih',
          label: 'TERIMA KASIH',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuC7fc-xnLExlyuBbQ7knXiaNA0HCW890L-NEltJHOV8Tzf6DcHz_3dfmXIg9dsl0gDRU4Wmq0wg_JY5pQrsyjAj7YrQa0ACnYhzf5VqEBCoEytcJOYXhVakQFiKKBygAaePGOL4Hrgxcz1puMDXCJbblW43UaF2EdXULNpQk0tkIZiwiLf3LDtZKBm2ObecbOVVFUBdHsAFE0UJUYx7MCQNpcV2QMw5Wgp0Ru_yGZfP',
          deskripsiGerakan:
              'Sentuhkan ujung jemari tangan kanan ke dekat dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.',
          kategori: 'Ungkapan',
        ),
        Sign(
          id: 'sign_halo',
          label: 'HALO',
          gambarUrl:
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDK7ZLho8DYFOtTWH6VAyMk_VkrmfkbWuBBJ60x6kCTVWQ8KGzpSj0freYkMV6gwtMR9eF-FaImwOfgRsoQwjnoVO7lArBJcFmx-UVbYn1C_qosFcbmFXuZ5M-qMicz6rOQjtnZKFJ-7zYpqPBKpnEyIiS4u_0TYL8NuSDhFuCp5X9lK4QMv1SojO1xyPAbkNOYtgz-xROxusXshV1y5dk-Kexqqjpg7aGgRFCUF_Gu',
          deskripsiGerakan:
              'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.',
          kategori: 'Ungkapan',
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
      return defaultBisindoLessons.map((l) {
        final isDone = completedIds.contains(l.id) || l.isCompleted;
        return l.copyWith(isCompleted: isDone);
      }).toList();
    }

    return dtos.map((dto) {
      final domain = dto.toDomain();
      final isDone = completedIds.contains(domain.id) || domain.isCompleted;
      return domain.copyWith(isCompleted: isDone);
    }).toList();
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
  }

  Set<String> getCompletedLessonIds() {
    return storage.getCompletedLessonIds();
  }
}

