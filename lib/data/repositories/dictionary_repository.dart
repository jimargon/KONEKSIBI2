import '../../domain/models/saved_sign.dart';
import '../../domain/models/sign.dart';
import '../models/sign_dto.dart';
import '../services/api_client.dart';
import '../services/database_service.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

/// Repository untuk Kamus Isyarat BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth untuk pencarian, bookmark, dan katalog isyarat.
class DictionaryRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;
  final DatabaseService? databaseService;

  DictionaryRepository({
    this.supabaseService,
    required this.apiClient,
    required this.storage,
    this.databaseService,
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
      dialek: 'Dialek Jakarta',
    ),
    Sign(
      id: 'dict_tolong',
      label: 'Tolong / Bantu',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCdg9IBwnmaOKOPD4Pn7bxLJGoP-wuJBoB_56-DTt-Mjc0JbAYqJdGp14_P_bTrpJJWIbegsEgqYt3uCM7XFwlmvKNLkCdRzroQL7aVLxOf9jYxP7Nbr5k62O2odTm_1SyFb4C8oQmcxmMgxYMhU0UiMRJCwoP8EVlHfLvI028Tk296EH_-Gmtc5c1u1jnnEdBmOOrf8qXNxME6xkvCTr8dJ_bJgqGlCAC2D3dX1gOU',
      deskripsiGerakan:
          'Meminta bantuan atau uluran tangan dengan telapak tangan saling menopang ke atas.',
      kategori: 'Sapaan',
      dialek: 'Semua BISINDO',
    ),
    Sign(
      id: 'dict_teman',
      label: 'Teman / Sahabat',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCEofhBluMYNP8cpGxxSgDE4-pg1Vr_fANeeL0wTn4Q2yeYvMXIErG4GikqnnSAcK6hi0haYBlhf_tXWuvooVNkgZM8mQZEWFXmPvOQUnWDkefsbm_CZGF_Gf7rFpt1b8z4tJNdgHz5XcamNG1fQc38RD2XkSI92CnWSH-yHNfkv_MIjtTDT0AR3HtF2JAiodzmAtOmjrGUu0roSd-Z1jDhJQ9BcxJq_jJPnE6G9FxJ',
      deskripsiGerakan:
          'Mengaitkan kedua jari telunjuk saling bertaut sebagai simbol ikatan persahabatan erat.',
      kategori: 'Keluarga',
      dialek: 'Semua BISINDO',
    ),
    Sign(
      id: 'dict_tidur',
      label: 'Tidur',
      gambarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBnS0lpK_s3XH-t2qiI0kxAA8f__5wnDF2RVQ9NJXgZNfU2qQvpcxnvN0exh7PR7Zo01nClBuCmWVX9uwHWe39gZJZ-ZJnQPGo7D3dewRq_Oj5YCjuwKDfBgNEvi2XV9zU2_mnK5HVnBBfO37N8SRXlk-NU0bWGmfLB24ZRVxBbFIK9pKpp5QoyR2NyUkQX7HqvsC-HkFy6aDLl46YcQjXd58ft2npLr95oj4LVhDSP',
      deskripsiGerakan:
          'Tangan merapat di sisi pipi dengan kepala miring santun melambangkan istirahat tidur.',
      kategori: 'Harian',
      dialek: 'Semua BISINDO',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi (gambar gestur halo terverifikasi)
    Sign(
      id: 'dict_halo',
      label: 'Halo',
      gambarUrl: '',
      deskripsiGerakan:
          'Buka telapak tangan ke depan dekat pelipis, lambaikan perlahan untuk menyapa.',
      kategori: 'Sapaan',
      dialek: 'Dialek Jakarta',
    ),
    Sign(
      id: 'dict_matur_nuwun',
      label: 'Matur Nuwun (Yogyakarta)',
      gambarUrl: '',
      deskripsiGerakan:
          'Variasi dialek BISINDO Jawa/Yogyakarta: kedua telapak tangan merapat di dada dengan sedikit membungkuk santun.',
      kategori: 'Sapaan',
      dialek: 'Varian Daerah',
    ),
    Sign(
      id: 'dict_arek_suroboyo',
      label: 'Kanca / Rek (Jawa Timur)',
      gambarUrl: '',
      deskripsiGerakan:
          'Variasi dialek BISINDO Surabaya: gestur tepuk bahu santai menandakan persahabatan akrab sesama kanca/arek.',
      kategori: 'Keluarga',
      dialek: 'Varian Daerah',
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

  Future<void> _ensureSeeded() async {
    if (databaseService != null) {
      final signsMap = defaultBisindoSigns.map((s) => {
        'id': s.id,
        'label': s.label,
        'kategori': s.kategori ?? 'Umum',
        'dialek': s.dialek ?? 'Semua BISINDO',
        'deskripsi_gerakan': s.deskripsiGerakan,
        'gambar_url': s.gambarUrl,
        'kesulitan': 1,
      }).toList();
      await databaseService!.seedSignsIfEmpty(signsMap);
    }
  }

  Future<List<Sign>> getSigns({
    String? kategori,
    String? dialek,
    String? letterPrefix,
    String? searchQuery,
  }) async {
    // 1. Coba query terindeks dari database SQLite lokal
    if (databaseService != null) {
      try {
        await _ensureSeeded();
        final rows = await databaseService!.querySigns(
          kategori: kategori,
          dialek: dialek,
          letterPrefix: letterPrefix,
          searchQuery: searchQuery,
        );
        if (rows.isNotEmpty) {
          return rows.map((r) => Sign(
            id: r['id'] as String,
            label: r['label'] as String,
            gambarUrl: r['gambar_url'] as String? ?? '',
            deskripsiGerakan: r['deskripsi_gerakan'] as String? ?? '',
            kategori: r['kategori'] as String?,
            dialek: r['dialek'] as String?,
          )).toList();
        }
      } catch (_) {}
    }

    // 2. Fallback: Supabase / Cache / Default Memory
    List<SignDto> dtos = [];

    if (supabaseService != null) {
      try {
        dtos = await supabaseService!.getSigns();
      } catch (_) {}
    }

    if (dtos.isEmpty) {
      try {
        dtos = await apiClient.getSigns();
      } catch (_) {}
    }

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

    if (dialek != null && dialek.isNotEmpty && dialek.toLowerCase() != 'semua' && dialek.toLowerCase() != 'semua bisindo') {
      list = list.where((s) => s.dialek == dialek || s.dialek == 'Semua BISINDO').toList();
    }

    if (kategori != null && kategori.isNotEmpty && kategori.toLowerCase() != 'semua' && kategori.toLowerCase() != 'populer') {
      list = list.where((s) => s.kategori?.toLowerCase() == kategori.toLowerCase()).toList();
    }

    if (letterPrefix != null && letterPrefix.isNotEmpty) {
      list = list.where((s) => s.label.toLowerCase().startsWith(letterPrefix.toLowerCase())).toList();
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final clean = searchQuery.trim().toLowerCase();
      list = list.where((s) {
        final matchLabel = s.label.toLowerCase().contains(clean);
        final matchDesc = s.deskripsiGerakan.toLowerCase().contains(clean);
        final matchCat = s.kategori?.toLowerCase().contains(clean) ?? false;
        return matchLabel || matchDesc || matchCat;
      }).toList();
    }

    return list;
  }

  Future<List<Sign>> searchSigns(String query) async {
    return getSigns(searchQuery: query);
  }

  Future<Sign?> getSignById(String id) async {
    final all = await getSigns();
    try {
      return all.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  // --- Operasi CRUD Kamus Tersimpan (Saved Signs) ---

  final Map<String, String> _inMemoryNotes = {};

  /// Create: Simpan kata ke daftar kamus tersimpan
  Future<void> saveSign(String signId, {String? catatan}) async {
    if (catatan != null && catatan.isNotEmpty) {
      _inMemoryNotes[signId] = catatan;
    }
    await storage.toggleBookmarkSign(signId);
    final userId = storage.getUser()?.id ?? 'guest';
    if (databaseService != null) {
      await databaseService!.insertSavedSign(userId, signId, catatan: catatan);
    }
  }

  /// Read: Mengambil daftar kosakata tersimpan
  Future<List<SavedSign>> getSavedSigns() async {
    final userId = storage.getUser()?.id ?? 'guest';
    if (databaseService != null) {
      try {
        final rows = await databaseService!.getSavedSigns(userId);
        return rows.map((r) {
          final sign = Sign(
            id: r['sign_id'] as String,
            label: r['label'] as String? ?? '',
            gambarUrl: r['gambar_url'] as String? ?? '',
            deskripsiGerakan: r['deskripsi_gerakan'] as String? ?? '',
            kategori: r['kategori'] as String?,
            dialek: r['dialek'] as String?,
          );
          return SavedSign(
            id: r['saved_id'] as int?,
            userId: r['user_id'] as String,
            signId: r['sign_id'] as String,
            catatan: r['catatan'] as String? ?? _inMemoryNotes[r['sign_id']],
            savedAt: DateTime.tryParse(r['saved_at'] as String? ?? '') ?? DateTime.now(),
            sign: sign,
          );
        }).toList();
      } catch (_) {}
    }
    return [];
  }

  /// Update: Mengubah catatan / penanda kata tersimpan
  Future<void> updateSavedNote(String signId, String catatan) async {
    _inMemoryNotes[signId] = catatan;
    final userId = storage.getUser()?.id ?? 'guest';
    if (databaseService != null) {
      await databaseService!.updateSavedSignNote(userId, signId, catatan);
    }
  }

  /// Delete: Menghapus kata dari daftar simpanan
  Future<void> deleteSavedSign(String signId) async {
    _inMemoryNotes.remove(signId);
    final set = storage.getBookmarkedSignIds();
    set.remove(signId);
    // sync SharedPreferences
    await storage.toggleBookmarkSign(signId);
    if (storage.isSignBookmarked(signId)) {
      await storage.toggleBookmarkSign(signId);
    }
    final userId = storage.getUser()?.id ?? 'guest';
    if (databaseService != null) {
      await databaseService!.deleteSavedSign(userId, signId);
    }
  }

  /// Mengambil map signId -> catatan
  Future<Map<String, String>> getSavedNotesMap() async {
    final userId = storage.getUser()?.id ?? 'guest';
    if (databaseService != null) {
      try {
        final dbNotes = await databaseService!.getSavedNotesMap(userId);
        return {..._inMemoryNotes, ...dbNotes};
      } catch (_) {}
    }
    return Map<String, String>.from(_inMemoryNotes);
  }

  bool isBookmarked(String signId) {
    return storage.isSignBookmarked(signId);
  }

  Future<bool> toggleBookmark(String signId) async {
    final willSave = !isBookmarked(signId);
    if (willSave) {
      await saveSign(signId);
      return true;
    } else {
      await deleteSavedSign(signId);
      return false;
    }
  }

  Set<String> getBookmarkedIds() {
    return storage.getBookmarkedSignIds();
  }

  /// Menghitung jumlah total kata di database SQLite
  Future<int> getTotalSignCount() async {
    if (databaseService != null) {
      try {
        await _ensureSeeded();
        final count = await databaseService!.getSignsCount();
        if (count > 0) return count;
      } catch (_) {}
    }
    return defaultBisindoSigns.length;
  }
}

