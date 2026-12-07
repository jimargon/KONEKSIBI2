import 'package:flutter/material.dart';
import '../../../../data/repositories/dictionary_repository.dart';
import '../../../../domain/models/sign.dart';

class DictionaryViewModel extends ChangeNotifier {
  final DictionaryRepository dictionaryRepository;

  DictionaryViewModel({required this.dictionaryRepository});

  List<Sign> _signs = [];
  List<Sign> get signs => _signs;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  String _selectedCategory = 'Semua';
  String get selectedCategory => _selectedCategory;

  String _selectedDialect = 'Semua BISINDO';
  String get selectedDialect => _selectedDialect;

  String? _selectedLetter;
  String? get selectedLetter => _selectedLetter;

  // Hanya 'Semua BISINDO': tab 'Dialek Jakarta' dan 'Varian Daerah'
  // dihapus karena datanya tidak ada (isinya sama dengan Semua BISINDO
  // atau kosong). Ditampilkan lagi kalau datanya sudah ada di database.
  final List<String> dialects = const [
    'Semua BISINDO',
  ];

  // Hanya kategori yang benar-benar ada di database (kolom kategori
  // tabel signs): Abjad, Angka, Sapaan. 'Populer', 'Keluarga',
  // 'Makanan', 'Pekerjaan', 'Medis', 'Sekolah' dihapus karena kosong.
  final List<String> categories = const [
    'Semua',
    'Abjad',
    'Angka',
    'Sapaan',
  ];

  // Alfabet lengkap A-Z (sebelumnya O, Q, V, X, Z tidak ada).
  final List<String> alphabets = const [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  Map<String, String> _savedNotes = {};
  Map<String, String> get savedNotes => _savedNotes;
  String getNote(String signId) => _savedNotes[signId] ?? '';

  Set<String> get bookmarkedIds => dictionaryRepository.getBookmarkedIds();

  bool isBookmarked(String signId) => dictionaryRepository.isBookmarked(signId);

  List<Sign> get filteredSigns {
    var list = _signs;

    // Pencarian, kategori, dan huruf diterapkan BERSAMAAN — sebelumnya
    // pencarian mengembalikan hasil lebih awal dan kategori diabaikan,
    // jadi cari "Halo" lalu ketuk chip "Angka" tetap menampilkan HALO.
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.length == 1) {
        // Satu huruf: cocokkan label secara tepat/awalan saja. Sebelumnya
        // pencocokan substring membuat cari "A" mengembalikan "0", "1",
        // dan puluhan entri lain karena deskripsinya mengandung huruf "a".
        list = list
            .where((s) => s.label.toLowerCase().startsWith(q))
            .toList();
      } else {
        list = list.where((s) {
          return s.label.toLowerCase().contains(q) ||
              s.deskripsiGerakan.toLowerCase().contains(q);
        }).toList();
      }
    }

    if (_selectedCategory != 'Semua') {
      list = list
          .where((s) => s.kategori?.toLowerCase() == _selectedCategory.toLowerCase())
          .toList();
    }

    if (_selectedLetter != null) {
      list = list
          .where((s) => s.label.toLowerCase().startsWith(_selectedLetter!.toLowerCase()))
          .toList();
    }

    // Dialek: hanya 'Semua BISINDO' yang ada, jadi tidak ada filter lagi.
    return list;
  }

  /// Muat ulang keadaan bookmark (dipanggil dari luar Kamus, mis. setelah
  /// bintang di pelajaran ditekan) supaya hitungan "disimpan" di Kamus ikut
  /// berubah — bookmarkedIds dibaca langsung dari store yang sama.
  void refreshBookmarkState() {
    notifyListeners();
  }

  Future<void> fetchSigns() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _signs = await dictionaryRepository.getSigns();
      _savedNotes = await dictionaryRepository.getSavedNotesMap();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memuat kamus: ${e.toString()}';
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    _selectedLetter = null;
    notifyListeners();
  }

  void setDialect(String dialect) {
    if (_selectedDialect != dialect) {
      _selectedDialect = dialect;
      notifyListeners();
    }
  }

  void setLetter(String letter) {
    if (_selectedLetter == letter) {
      _selectedLetter = null;
    } else {
      _selectedLetter = letter;
    }
    notifyListeners();
  }

  /// Mengembalikan true kalau isyarat ini sekarang tersimpan.
  /// notifyListeners SELALU jalan (finally) supaya bintang di daftar
  /// Kamus ikut berubah walau satu langkah penyimpanan gagal — sebelumnya
  /// saveSign di repository melempar di Web (throw SQLite tanpa try/catch)
  /// dan fungsi ini tidak pernah sampai ke notifyListeners(), jadi bintang
  /// tetap garis luar dan hitungan tetap 0.
  Future<bool> saveSign(String signId, {String? catatan}) async {
    var saved = false;
    try {
      saved = await dictionaryRepository.saveSign(signId, catatan: catatan);
    } catch (_) {
      saved = dictionaryRepository.isBookmarked(signId);
    } finally {
      try {
        _savedNotes = await dictionaryRepository.getSavedNotesMap();
      } catch (_) {}
      notifyListeners();
    }
    return saved;
  }

  Future<void> updateNote(String signId, String catatan) async {
    await dictionaryRepository.updateSavedNote(signId, catatan);
    _savedNotes[signId] = catatan;
    notifyListeners();
  }

  Future<void> deleteSavedSign(String signId) async {
    try {
      await dictionaryRepository.deleteSavedSign(signId);
    } finally {
      _savedNotes.remove(signId);
      notifyListeners();
    }
  }

  /// Mengembalikan true kalau isyarat ini sekarang tersimpan.
  Future<bool> toggleBookmark(String signId) async {
    var saved = false;
    try {
      saved = await dictionaryRepository.toggleBookmark(signId);
    } catch (_) {
      saved = dictionaryRepository.isBookmarked(signId);
    } finally {
      try {
        _savedNotes = await dictionaryRepository.getSavedNotesMap();
      } catch (_) {}
      notifyListeners();
    }
    return saved;
  }
}

