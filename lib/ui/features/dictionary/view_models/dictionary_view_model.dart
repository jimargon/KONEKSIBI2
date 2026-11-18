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

  String _selectedCategory = 'Populer';
  String get selectedCategory => _selectedCategory;

  String? _selectedLetter;
  String? get selectedLetter => _selectedLetter;

  final List<String> categories = const [
    'Populer',
    'Sapaan',
    'Keluarga',
    'Makanan',
    'Pekerjaan',
    'Medis',
    'Sekolah',
  ];

  final List<String> alphabets = const [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J',
    'K', 'L', 'M', 'N', 'P', 'R', 'S', 'T', 'U', 'W', 'Y',
  ];

  Set<String> get bookmarkedIds => dictionaryRepository.getBookmarkedIds();

  bool isBookmarked(String signId) => dictionaryRepository.isBookmarked(signId);

  List<Sign> get filteredSigns {
    List<Sign> list = _signs;

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      return list.where((s) {
        return s.label.toLowerCase().contains(q) ||
            s.deskripsiGerakan.toLowerCase().contains(q);
      }).toList();
    }

    if (_selectedLetter != null) {
      list = list
          .where((s) => s.label.toLowerCase().startsWith(_selectedLetter!.toLowerCase()))
          .toList();
    } else if (_selectedCategory != 'Populer' && _selectedCategory != 'Semua') {
      list = list
          .where((s) => s.kategori?.toLowerCase() == _selectedCategory.toLowerCase())
          .toList();
    }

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

  void setLetter(String letter) {
    if (_selectedLetter == letter) {
      _selectedLetter = null;
    } else {
      _selectedLetter = letter;
    }
    notifyListeners();
  }

  Future<void> toggleBookmark(String signId) async {
    await dictionaryRepository.toggleBookmark(signId);
    notifyListeners();
  }
}

