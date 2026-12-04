import 'package:flutter/material.dart';
import '../../../../data/repositories/lesson_repository.dart';
import '../../../../domain/models/lesson.dart';

class LessonListViewModel extends ChangeNotifier {
  final LessonRepository lessonRepository;

  LessonListViewModel({required this.lessonRepository});

  List<Lesson> _lessons = [];
  List<Lesson> get lessons => _lessons;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String _selectedCategory = 'Semua';
  String get selectedCategory => _selectedCategory;

  // Hanya kategori yang benar-benar ada di database: modul Abjad dan
  // Angka masuk 'Dasar', modul Sapaan masuk 'Sapaan'. Filter 'Harian'
  // dan 'Ungkapan' dihapus karena tidak ada datanya (selalu 0 Topik).
  final List<String> categories = const ['Semua', 'Dasar', 'Sapaan'];

  List<Lesson> get filteredLessons {
    final list = _selectedCategory == 'Semua'
        ? _lessons
        : _lessons.where((l) {
            final cat = l.kategori.toLowerCase();
            final selected = _selectedCategory.toLowerCase();
            if (cat == selected) return true;
            if (selected == 'dasar' && (cat == 'abjad' || cat == 'angka')) return true;
            if (selected == 'sapaan' && cat == 'percakapan') return true;
            return false;
          }).toList();
    final seenIds = <String>{};
    final seenKeys = <String>{};
    return list.where((l) {
      // Id saja tidak cukup: pelajaran yang sama bisa datang dari dua
      // sumber dengan id berbeda tapi judul dan kategori sama.
      if (!seenIds.add(l.id)) return false;
      return seenKeys.add(_dedupKey(l));
    }).toList();
  }

  /// Kunci identitas pelajaran untuk dedup: kategori + judul yang
  /// dinormalisasi (huruf kecil, spasi dan jenis tanda hubung disamakan).
  static String _dedupKey(Lesson lesson) {
    final title = lesson.judul
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .trim();
    return '${lesson.kategori.toLowerCase().trim()}|$title';
  }

  int get totalCompleted => _lessons.where((l) => l.isCompleted).length;
  double get overallProgress => _lessons.isEmpty ? 0.0 : totalCompleted / _lessons.length;

  final Map<String, double> _progressMap = {};

  double getProgressForLesson(Lesson lesson) {
    if (lesson.isCompleted) return 1.0;
    if (_progressMap.containsKey(lesson.id)) {
      return _progressMap[lesson.id]!;
    }
    // Jujur: 0 kalau belum ada progres tersimpan. Sebelumnya modul
    // pertama selalu tampil 80% dan modul kedua 45%.
    return 0.0;
  }

  double get activeLessonProgress {
    if (filteredLessons.isNotEmpty) {
      return getProgressForLesson(filteredLessons.first);
    }
    return 0.0;
  }

  Future<void> fetchLessons() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await lessonRepository.getLessons();
      final seenIds = <String>{};
      final seenKeys = <String>{};
      _lessons = fetched.where((l) {
        if (!seenIds.add(l.id)) return false;
        return seenKeys.add(_dedupKey(l));
      }).toList();

      for (final l in _lessons) {
        _progressMap[l.id] = await lessonRepository.getProgressForLesson(l);
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Gagal memuat materi: ${e.toString()}';
      notifyListeners();
    }
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }
}

