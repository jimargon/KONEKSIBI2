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

  String _selectedDialect = 'Semua BISINDO';
  String get selectedDialect => _selectedDialect;

  String? _selectedLetter;
  String? get selectedLetter => _selectedLetter;

  final List<String> dialects = const [
    'Semua BISINDO',
    'Dialek Jakarta',
    'Varian Daerah',
  ];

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

  Map<String, String> _savedNotes = {};
  Map<String, String> get savedNotes => _savedNotes;
  String getNote(String signId) => _savedNotes[signId] ?? '';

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

    if (_selectedDialect == 'Dialek Jakarta') {
      list = list
          .where((s) => s.dialek == null || s.dialek == 'Dialek Jakarta' || s.dialek == 'Semua BISINDO')
          .toList();
    } else if (_selectedDialect == 'Varian Daerah') {
      list = list
          .where((s) => s.dialek == 'Varian Daerah' || s.dialek == 'Daerah')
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

  Future<void> saveSign(String signId, {String? catatan}) async {
    await dictionaryRepository.saveSign(signId, catatan: catatan);
    _savedNotes = await dictionaryRepository.getSavedNotesMap();
    notifyListeners();
  }

  Future<void> updateNote(String signId, String catatan) async {
    await dictionaryRepository.updateSavedNote(signId, catatan);
    _savedNotes[signId] = catatan;
    notifyListeners();
  }

  Future<void> deleteSavedSign(String signId) async {
    await dictionaryRepository.deleteSavedSign(signId);
    _savedNotes.remove(signId);
    notifyListeners();
  }

  Future<void> toggleBookmark(String signId) async {
    await dictionaryRepository.toggleBookmark(signId);
    _savedNotes = await dictionaryRepository.getSavedNotesMap();
    notifyListeners();
  }
}

