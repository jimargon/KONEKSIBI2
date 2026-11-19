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

  final List<String> categories = const ['Semua', 'Dasar', 'Harian', 'Ungkapan'];

  List<Lesson> get filteredLessons {
    final list = _selectedCategory == 'Semua'
        ? _lessons
        : _lessons.where((l) {
            final cat = l.kategori.toLowerCase();
            final selected = _selectedCategory.toLowerCase();
            if (cat == selected) return true;
            if (selected == 'dasar' && (cat == 'abjad' || cat == 'angka')) return true;
            if (selected == 'harian' && cat == 'ungkapan') return true;
            return false;
          }).toList();
    final seen = <String>{};
    return list.where((l) => seen.add(l.id)).toList();
  }

  int get totalCompleted => _lessons.where((l) => l.isCompleted).length;
  double get overallProgress => _lessons.isEmpty ? 0.0 : totalCompleted / _lessons.length;

  Future<void> fetchLessons() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await lessonRepository.getLessons();
      final seenIds = <String>{};
      _lessons = fetched.where((l) => seenIds.add(l.id)).toList();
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

