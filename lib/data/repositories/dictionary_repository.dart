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
  /// TIDAK ADA lagi isyarat bawaan (hardcoded) di sini.
  /// Semua entri Kamus dibaca dari tabel signs di Supabase (proyek
  /// isyarat_app). Kalau database kosong atau offline dan tidak ada
  /// cache, Kamus kosong — jangan tampilkan entri palsu atau teks
  /// template TERIMA KASIH untuk semua isyarat.

  /// Ambil entri Kamus dari database Supabase DULU. Kalau offline,
  /// pakai cache lokal. Kalau tidak ada data sama sekali, kembalikan
  /// daftar kosong — jangan tampilkan entri bawaan atau teks template.
  Future<List<Sign>> getSigns({
    String? kategori,
    String? dialek,
    String? letterPrefix,
    String? searchQuery,
  }) async {
    List<SignDto> dtos = [];

    // 1. Supabase dulu (sumber data utama)
    if (supabaseService != null) {
      try {
        dtos = await supabaseService!.getSigns();
      } catch (_) {}
    }

    // 2. Kalau Supabase gagal, pakai cache lokal
    if (dtos.isEmpty) {
      try {
        final cached = storage.getCachedSigns();
        if (cached != null && cached.isNotEmpty) {
          dtos = cached;
        }
      } catch (_) {}
    }

    List<Sign> list = dtos.map((d) => d.toDomain()).toList();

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

  /// Create: Simpan kata ke daftar kamus tersimpan.
  /// Mengembalikan true kalau isyarat ini sekarang tersimpan, false kalau
  /// gagal disimpan. Toggle SharedPreferences dulu, lalu Supabase, lalu
  /// SQLite — langkah SQLite dibungkus try/catch karena di Web sqflite
  /// tidak punya implementasi (pubspec tidak ada sqflite_common_ffi_web)
  /// dan MissingPluginException-nya dulu melempar sampai ke pemanggil,
  /// sehingga UI Kamus tidak pernah diperbarui walau bookmark sudah
  /// tersimpan di SharedPreferences + Supabase.
  Future<bool> saveSign(String signId, {String? catatan}) async {
    if (catatan != null && catatan.isNotEmpty) {
      _inMemoryNotes[signId] = catatan;
    }
    await storage.toggleBookmarkSign(signId);
    final userId = storage.getUser()?.id ?? 'guest';
    if (supabaseService != null) {
      try {
        await supabaseService!.saveBookmark(signId);
      } catch (_) {}
    }
    if (databaseService != null) {
      try {
        await databaseService!.insertSavedSign(userId, signId, catatan: catatan);
      } catch (_) {
        // Web: SQLite tidak tersedia — SharedPreferences + Supabase sudah
        // menyimpan, jadi jangan gagalkan seluruh penyimpanan.
      }
    }
    return isBookmarked(signId);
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
      try {
        await databaseService!.updateSavedSignNote(userId, signId, catatan);
      } catch (_) {
        // Web: SQLite tidak tersedia — catatan di memori sudah disimpan.
      }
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
    if (supabaseService != null) {
      try {
        await supabaseService!.deleteBookmark(signId);
      } catch (_) {}
    }
    if (databaseService != null) {
      try {
        await databaseService!.deleteSavedSign(userId, signId);
      } catch (_) {
        // Web: SQLite tidak tersedia — SharedPreferences + Supabase sudah
        // menghapus, jadi jangan gagalkan seluruh penghapusan.
      }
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
      // Simpan dulu; kalau penyimpanannya gagal, pemberian lencana di
      // bawah tetap dicoba — jangan biarkan satu langkah yang gagal
      // membatalkan lencana. Lencana hanya diberikan kalau bookmark
      // benar-benar tersimpan (saved == true).
      bool saved = false;
      try {
        saved = await saveSign(signId);
      } catch (_) {
        saved = isBookmarked(signId);
      }
      // Lencana "Bookmark Pertama" diberikan saat bookmark benar-benar
      // tersimpan. Sebelumnya tidak ada jalur yang memberikannya, jadi
      // lencana ini tidak pernah terbuka walau sudah berkali-kali menyimpan.
      // Sebelumnya pemberian ini ada SETELAH await saveSign tanpa
      // try/catch sendiri — karena saveSign melempar di Web (throw
      // SQLite), pemberian lencana tidak pernah tercapai saat menyimpan.
      if (saved && supabaseService != null) {
        try {
          await supabaseService!.awardBadge('Bookmark Pertama');
        } catch (_) {}
      }
      return saved;
    } else {
      await deleteSavedSign(signId);
      return false;
    }
  }

  Set<String> getBookmarkedIds() {
    return storage.getBookmarkedSignIds();
  }

  /// Menghitung jumlah total kata di Kamus (dari database Supabase).
  Future<int> getTotalSignCount() async {
    final signs = await getSigns();
    return signs.length;
  }
}
