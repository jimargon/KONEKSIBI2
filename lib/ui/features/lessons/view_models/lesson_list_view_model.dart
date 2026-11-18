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
    if (_selectedCategory == 'Semua') {
      return _lessons;
    }
    return _lessons
        .where((l) => l.kategori.toLowerCase() == _selectedCategory.toLowerCase())
        .toList();
  }

  int get totalCompleted => _lessons.where((l) => l.isCompleted).length;
  double get overallProgress => _lessons.isEmpty ? 0.0 : totalCompleted / _lessons.length;

  Future<void> fetchLessons() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _lessons = await lessonRepository.getLessons();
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

