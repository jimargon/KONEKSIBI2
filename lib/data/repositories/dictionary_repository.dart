import '../../domain/models/sign.dart';
import '../models/sign_dto.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';

/// Repository untuk Kamus Isyarat BISINDO (PRD Bagian 10 & 11)
/// Single Source of Truth untuk pencarian dan katalog isyarat.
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

  /// Menghitung jumlah total kata di Kamus (dari database Supabase).
  Future<int> getTotalSignCount() async {
    final signs = await getSigns();
    return signs.length;
  }
}
