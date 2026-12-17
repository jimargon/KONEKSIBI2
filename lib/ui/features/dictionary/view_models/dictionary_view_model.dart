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

  // Kata populer untuk chip pencarian cepat. Daftarnya disaring dari
  // isyarat yang benar-benar ada di data, supaya chip tidak pernah
  // menghasilkan pencarian kosong (sebelumnya 'Teman' dan 'Tidur'
  // tampil padahal isyaratnya belum ada).
  List<String> get popularWords {
    const preferred = ['Terima Kasih', 'Maaf', 'Halo', 'Teman', 'Tidur'];
    return preferred
        .where((word) => _signs.any(
              (s) => s.label.toLowerCase().contains(word.toLowerCase()),
            ))
        .toList();
  }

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

  Future<void> fetchSigns() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _signs = await dictionaryRepository.getSigns();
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

}
