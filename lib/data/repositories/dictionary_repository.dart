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
  /// Deskripsi A, B, C, 1, HALO, dan TERIMA KASIH mengikuti seed di
  /// supabase_schema.sql dan docs/BISINDO_REFERENCE.md; semuanya masih
  /// perlu validasi guru Tuli. Deskripsi MAAF dan TOLONG di bawah belum
  /// terverifikasi menurut referensi itu, jangan jadikan patokan akhir.
  static const List<Sign> defaultBisindoSigns = [
    Sign(
      id: 'dict_terima_kasih',
      label: 'Terima Kasih',
      // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto yang sama dengan isyarat C.
      gambarUrl: '',
      deskripsiGerakan:
          'Sentuhkan ujung jari tangan kanan ke dagu/bibir bawah, lalu gerakkan mendatar ke depan dengan ramah.',
      kategori: 'Sapaan',
      dialek: 'Dialek Jakarta',
      arahGerak: 'Depan Dagu Mengayun ke Depan Bawah',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Posisi Awal', description: 'Buka telapak tangan datar dengan jari-jari rapat menghadap ke dalam. Dekatkan ujung jari ke area dagu tanpa menekan keras.'),
        SignStep(stepNumber: 2, title: 'Gerakan Mengayun', description: 'Gerakkan telapak tangan ke arah depan bawah secara lembut dan rileks, mengarah ke hadapan lawan bicara.'),
        SignStep(stepNumber: 3, title: 'Ekspresi Wajah & Sentuhan', description: 'Sertakan senyuman ramah dan sedikit anggukan kepala santun. Ekspresi wajah adalah unsur gramatikal penting dalam BISINDO.'),
      ],
      perhatianKhusus: 'Gunakan satu tangan dominan secara wajar dan rileks. Menggunakan dua tangan umumnya memberi penekanan formal yang jarang dipakai dalam obrolan sehari-hari.',
      tipeTangan: 'Tangan Dominan',
      tipeGerakan: 'Gerakan Satu Arah',
      levelKesulitan: 'Dasar',
    ),
    Sign(
      id: 'dict_tolong',
      label: 'Tolong / Bantu',
      // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto yang sama dengan isyarat 1. Deskripsi TOLONG belum terverifikasi (docs/BISINDO_REFERENCE.md), jangan jadikan patokan.
      gambarUrl: '',
      deskripsiGerakan:
          'Meminta bantuan atau uluran tangan dengan telapak tangan saling menopang ke atas.',
      kategori: 'Sapaan',
      dialek: 'Semua BISINDO',
    ),
    Sign(
      id: 'dict_teman',
      label: 'Teman / Sahabat',
      // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto yang sama dengan isyarat 2.
      gambarUrl: '',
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
          'Buka telapak tangan menghadap ke depan di dekat pelipis, lambaikan perlahan ke kanan.',
      kategori: 'Sapaan',
      dialek: 'Dialek Jakarta',
      arahGerak: 'Samping Pelipis Melambai ke Kanan',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Posisi Awal', description: 'Angkat tangan dominan terbuka di samping pelipis atau dahi dengan telapak menghadap ke depan.'),
        SignStep(stepNumber: 2, title: 'Lambaian Ramah', description: 'Lambaikan telapak tangan ke sisi luar kanan perlahan 1-2 kali secara santai.'),
        SignStep(stepNumber: 3, title: 'Ekspresi Kontak Mata', description: 'Jaga kontak mata langsung dan tampilkan senyuman hangat menyapa.'),
      ],
      perhatianKhusus: 'Gerakan lambaian tidak perlu terlalu lebar; cukup gerakan pergelangan tangan yang luwes disertai kontak mata ramah.',
      tipeTangan: 'Tangan Dominan',
      tipeGerakan: 'Gerakan Berulang',
      levelKesulitan: 'Dasar',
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
      // TODO(SQA-F04): foto asli belum ada. Sebelumnya memakai URL foto yang sama dengan isyarat A. Deskripsi MAAF belum terverifikasi (docs/BISINDO_REFERENCE.md), jangan jadikan patokan.
      gambarUrl: '',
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
      arahGerak: 'Depan Dada, Satukan Jempol ke Atas',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Posisi Awal', description: 'Kepalkan kedua tangan setinggi dada secara sejajar menghadap ke depan.'),
        SignStep(stepNumber: 2, title: 'Bentuk Huruf A', description: 'Satukan kedua ujung ibu jari (jempol) ke arah atas sehingga membentuk segitiga huruf A khas BISINDO.'),
        SignStep(stepNumber: 3, title: 'Kerapian Gerak', description: 'Pastikan jari-jemari lainnya tetap mengepal rapi dan posisi tangan tidak menutupi wajah.'),
      ],
      perhatianKhusus: 'BISINDO umumnya menggunakan dua tangan untuk abjad A. Pastikan kedua ujung jempol bertemu presisi tanpa bergetar.',
      tipeTangan: 'Dua Tangan',
      tipeGerakan: 'Gerakan Statis',
      levelKesulitan: 'Dasar',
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
      arahGerak: 'Tangan Tegak Menghadap Depan',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Posisi Tangan', description: 'Angkat tangan dominan setinggi dada dengan telapak tangan menghadap ke depan.'),
        SignStep(stepNumber: 2, title: 'Susunan Jari', description: 'Rapatkan dan tegakkan empat jari (telunjuk hingga kelingking) lurus ke atas.'),
        SignStep(stepNumber: 3, title: 'Tekuk Ibu Jari', description: 'Tekuk ibu jari melintang di depan telapak tangan tanpa menutupi pangkal empat jari lainnya.'),
      ],
      perhatianKhusus: 'Ibu jari ditekuk rapi di depan telapak tangan. Jaga keempat jari tetap lurus dan tidak renggang.',
      tipeTangan: 'Satu Tangan (Dominan)',
      tipeGerakan: 'Gerakan Statis',
      levelKesulitan: 'Dasar',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi
    Sign(
      id: 'dict_c',
      label: 'C (Abjad)',
      gambarUrl: '',
      deskripsiGerakan:
          'Lengkungkan telapak tangan kanan menyerupai huruf C ke arah depan.',
      kategori: 'Populer',
      arahGerak: 'Lengkungan Telapak Menghadap Depan',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Posisi Tangan', description: 'Posisikan tangan dominan di depan dada menghadap sedikit menyamping.'),
        SignStep(stepNumber: 2, title: 'Membentuk Huruf C', description: 'Lengkungkan keempat jari dan ibu jari saling berhadapan menyerupai huruf C.'),
        SignStep(stepNumber: 3, title: 'Kelengkungan Presisi', description: 'Pastikan celah lengkungan terlihat jelas oleh lawan bicara.'),
      ],
      perhatianKhusus: 'Bentuk kurva harus cukup lebar sehingga menyerupai setengah lingkaran yang terbaca jelas.',
      tipeTangan: 'Satu Tangan (Dominan)',
      tipeGerakan: 'Gerakan Statis',
      levelKesulitan: 'Dasar',
    ),
    // TODO(SQA-F04): butuh konten terverifikasi
    Sign(
      id: 'dict_1',
      label: '1 (Satu)',
      gambarUrl: '',
      deskripsiGerakan:
          'Tegakkan jari telunjuk ke atas dengan jari lainnya mengepal.',
      kategori: 'Populer',
      arahGerak: 'Depan Dada Mengarah ke Atas',
      langkahPanduan: const [
        SignStep(stepNumber: 1, title: 'Kepalkan Jari', description: 'Kepalkan seluruh jari tangan dominan di depan dada.'),
        SignStep(stepNumber: 2, title: 'Tegakkan Telunjuk', description: 'Tegakkan satu jari telunjuk lurus ke atas dengan punggung tangan menghadap ke depan.'),
        SignStep(stepNumber: 3, title: 'Kunci Jempol', description: 'Pastikan ibu jari mengunci jari-jari lain yang tertekuk agar posisi tangan kokoh.'),
      ],
      perhatianKhusus: 'Jangan miringkan telunjuk; posisikan tegak lurus agar tidak tertukar dengan angka atau isyarat lain.',
      tipeTangan: 'Satu Tangan (Dominan)',
      tipeGerakan: 'Gerakan Statis',
      levelKesulitan: 'Dasar',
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


  /// Data bawaan berdasarkan id, untuk melengkapi isyarat yang dibaca dari
  /// SQLite (yang hanya menyimpan kolom dasar) dengan langkah panduan per
  /// isyarat. Tanpa ini, detail kamus tetap menampilkan langkah isyarat
  /// lain untuk A, B, dan C.
  static final Map<String, Sign> _defaultSignById = {
    for (final s in defaultBisindoSigns) s.id: s,
  };

  static Sign _withGuide(Sign sign) {
    final bawaan = _defaultSignById[sign.id];
    if (bawaan == null) return sign;
    if (bawaan.langkahPanduan == null &&
        bawaan.arahGerak == null &&
        bawaan.perhatianKhusus == null) {
      return sign;
    }
    return Sign(
      id: sign.id,
      label: sign.label,
      gambarUrl: sign.gambarUrl,
      deskripsiGerakan: sign.deskripsiGerakan,
      kategori: sign.kategori,
      arahGerak: sign.arahGerak ?? bawaan.arahGerak,
      langkahPanduan: sign.langkahPanduan ?? bawaan.langkahPanduan,
      perhatianKhusus: sign.perhatianKhusus ?? bawaan.perhatianKhusus,
      tipeTangan: sign.tipeTangan ?? bawaan.tipeTangan,
      tipeGerakan: sign.tipeGerakan ?? bawaan.tipeGerakan,
      levelKesulitan: sign.levelKesulitan ?? bawaan.levelKesulitan,
      dialek: sign.dialek,
    );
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
          return rows.map((r) => _withGuide(Sign(
            id: r['id'] as String,
            label: r['label'] as String,
            gambarUrl: r['gambar_url'] as String? ?? '',
            deskripsiGerakan: r['deskripsi_gerakan'] as String? ?? '',
            kategori: r['kategori'] as String?,
            dialek: r['dialek'] as String?,
          ))).toList();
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

    return list.map(_withGuide).toList();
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

