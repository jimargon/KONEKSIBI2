import '../../domain/models/sign.dart';
import '../models/sign_dto.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

/// Repository untuk Kamus Isyarat BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth untuk pencarian, bookmark, dan katalog isyarat.
class DictionaryRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;

  DictionaryRepository({
    this.supabaseService,
    required this.apiClient,
    required this.storage,
  });

  /// Kosakata bawaan BISINDO sesuai katalog desain Stitch
  static const List<Sign> defaultBisindoSigns = [
    Sign(
      id: 'dict_terima_kasih',
      label: 'Terima Kasih',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuDK7ZLho8DYFOtTWH6VAyMk_VkrmfkbWuBBJ60x6kCTVWQ8KGzpSj0freYkMV6gwtMR9eF-FaImwOfgRsoQwjnoVO7lArBJcFmx-UVbYn1C_qosFcbmFXuZ5M-qMicz6rOQjtnZKFJ-7zYpqPBKpnEyIiS4u_0TYL8NuSDhFuCp5X9lK4QMv1SojO1xyPAbkNOYtgz-xROxusXshV1y5dk-Kexqqjpg7aGgRFCUF_Gu',
      deskripsiGerakan:
          'Ungkapan rasa syukur dan penghargaan santun dengan telapak tangan terbuka menjauh dari dagu.',
      kategori: 'Sapaan',
    ),
    Sign(
      id: 'dict_tolong',
      label: 'Tolong / Bantu',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCdg9IBwnmaOKOPD4Pn7bxLJGoP-wuJBoB_56-DTt-Mjc0JbAYqJdGp14_P_bTrpJJWIbegsEgqYt3uCM7XFwlmvKNLkCdRzroQL7aVLxOf9jYxP7Nbr5k62O2odTm_1SyFb4C8oQmcxmMgxYMhU0UiMRJCwoP8EVlHfLvI028Tk296EH_-Gmtc5c1u1jnnEdBmOOrf8qXNxME6xkvCTr8dJ_bJgqGlCAC2D3dX1gOU',
      deskripsiGerakan:
          'Meminta bantuan atau uluran tangan dengan telapak tangan saling menopang ke atas.',
      kategori: 'Sapaan',
    ),
    Sign(
      id: 'dict_teman',
      label: 'Teman / Sahabat',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCEofhBluMYNP8cpGxxSgDE4-pg1Vr_fANeeL0wTn4Q2yeYvMXIErG4GikqnnSAcK6hi0haYBlhf_tXWuvooVNkgZM8mQZEWFXmPvOQUnWDkefsbm_CZGF_Gf7rFpt1b8z4tJNdgHz5XcamNG1fQc38RD2XkSI92CnWSH-yHNfkv_MIjtTDT0AR3HtF2JAiodzmAtOmjrGUu0roSd-Z1jDhJQ9BcxJq_jJPnE6G9FxJ',
      deskripsiGerakan:
          'Mengaitkan kedua jari telunjuk saling bertaut sebagai simbol ikatan persahabatan erat.',
      kategori: 'Keluarga',
    ),
    Sign(
      id: 'dict_tidur',
      label: 'Tidur',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBnS0lpK_s3XH-t2qiI0kxAA8f__5wnDF2RVQ9NJXgZNfU2qQvpcxnvN0exh7PR7Zo01nClBuCmWVX9uwHWe39gZJZ-ZJnQPGo7D3dewRq_Oj5YCjuwKDfBgNEvi2XV9zU2_mnK5HVnBBfO37N8SRXlk-NU0bWGmfLB24ZRVxBbFIK9pKpp5QoyR2NyUkQX7HqvsC-HkFy6aDLl46YcQjXd58ft2npLr95oj4LVhDSP',
      deskripsiGerakan:
          'Tangan merapat di sisi pipi dengan kepala miring santun melambangkan istirahat tidur.',
      kategori: 'Harian',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi (gambar gestur halo terverifikasi)
    Sign(
      id: 'dict_halo',
      label: 'Halo',
      gambarUrl: '',
      deskripsiGerakan:
          'Buka telapak tangan ke depan dekat pelipis, lambaikan perlahan untuk menyapa.',
      kategori: 'Sapaan',
    ),
    Sign(
      id: 'dict_maaf',
      label: 'Maaf',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuC7fc-xnLExlyuBbQ7knXiaNA0HCW890L-NEltJHOV8Tzf6DcHz_3dfmXIg9dsl0gDRU4Wmq0wg_JY5pQrsyjAj7YrQa0ACnYhzf5VqEBCoEytcJOYXhVakQFiKKBygAaePGOL4Hrgxcz1puMDXCJbblW43UaF2EdXULNpQk0tkIZiwiLf3LDtZKBm2ObecbOVVFUBdHsAFE0UJUYx7MCQNpcV2QMw5Wgp0Ru_yGZfP',
      deskripsiGerakan:
          'Kepalkan tangan kanan lalu usapkan memutar perlahan di atas dada dengan wajah penyesalan.',
      kategori: 'Sapaan',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi (aset gestur abjad & angka di kamus)
    Sign(
      id: 'dict_a',
      label: 'A (Abjad)',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuC7fc-xnLExlyuBbQ7knXiaNA0HCW890L-NEltJHOV8Tzf6DcHz_3dfmXIg9dsl0gDRU4Wmq0wg_JY5pQrsyjAj7YrQa0ACnYhzf5VqEBCoEytcJOYXhVakQFiKKBygAaePGOL4Hrgxcz1puMDXCJbblW43UaF2EdXULNpQk0tkIZiwiLf3LDtZKBm2ObecbOVVFUBdHsAFE0UJUYx7MCQNpcV2QMw5Wgp0Ru_yGZfP',
      deskripsiGerakan:
          'Kepalkan kedua tangan, satukan kedua ujung jempol ke atas membentuk segitiga abjad A khas BISINDO.',
      kategori: 'Populer',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi
    Sign(
      id: 'dict_b',
      label: 'B (Abjad)',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuC3eK6vy9CEK_zuifNbla-sDPWC9EVsIkqSNtwIERez2G0H0uFV5LU5KPdOTlFcdmGC7vHbY0HJhJ-Jc6K4JNgvWWYDbVBw7HF0IsNZaLmKOaq68O9AwXwon9LY9zbom-8bKx4Tza9Ae-8_xTbrOsbP4y5AM2DG9iMJeJ7ltBeFxC6qyMCwL-Uen_srEcE0-WZrdU24FxGPNTM0-BdZsOsenW7t17EBXSZ5rRqh6blS',
      deskripsiGerakan:
          'Buka empat jari tangan kanan ke atas, tekuk jempol menyentuh telapak tangan.',
      kategori: 'Populer',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi
    Sign(
      id: 'dict_c',
      label: 'C (Abjad)',
      gambarUrl: '',
      deskripsiGerakan:
          'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.',
      kategori: 'Populer',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi
    Sign(
      id: 'dict_1',
      label: '1 (Satu)',
      gambarUrl: '',
      deskripsiGerakan:
          'Tegakkan jari telunjuk ke atas dengan empat jari lainnya mengepal rapat.',
      kategori: 'Populer',
    ),
  ];

  Future<List<Sign>> getSigns({String? kategori, String? letterPrefix}) async {
    List<SignDto> dtos = [];

    // 1. Supabase
    if (supabaseService != null) {
      try {
        dtos = await supabaseService!.getSigns();
      } catch (_) {}
    }

    // 2. ApiClient
    if (dtos.isEmpty) {
      try {
        dtos = await apiClient.getSigns();
      } catch (_) {}
    }

    // 3. Cache
    if (dtos.isEmpty) {
      final cached = storage.getCachedSigns();
      if (cached != null && cached.isNotEmpty) {
        dtos = cached;
      }
    }

    List<Sign> list;
    if (dtos.isEmpty) {
      list = defaultBisindoSigns;
    } else {
      list = dtos.map((d) => d.toDomain()).toList();
    }

    if (kategori != null && kategori.isNotEmpty && kategori.toLowerCase() != 'semua' && kategori.toLowerCase() != 'populer') {
      list = list.where((s) => s.kategori?.toLowerCase() == kategori.toLowerCase()).toList();
    }

    if (letterPrefix != null && letterPrefix.isNotEmpty) {
      list = list.where((s) => s.label.toLowerCase().startsWith(letterPrefix.toLowerCase())).toList();
    }

    return list;
  }

  Future<List<Sign>> searchSigns(String query) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) {
      return getSigns();
    }

    final all = await getSigns();
    return all.where((s) {
      final matchLabel = s.label.toLowerCase().contains(clean);
      final matchDesc = s.deskripsiGerakan.toLowerCase().contains(clean);
      final matchCat = s.kategori?.toLowerCase().contains(clean) ?? false;
      return matchLabel || matchDesc || matchCat;
    }).toList();
  }

  Future<Sign?> getSignById(String id) async {
    final all = await getSigns();
    try {
      return all.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  bool isBookmarked(String signId) {
    return storage.isSignBookmarked(signId);
  }

  Future<bool> toggleBookmark(String signId) async {
    return await storage.toggleBookmarkSign(signId);
  }

  Set<String> getBookmarkedIds() {
    return storage.getBookmarkedSignIds();
  }
}

