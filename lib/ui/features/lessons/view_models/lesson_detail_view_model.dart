import 'package:flutter/material.dart';
import '../../../../data/repositories/lesson_repository.dart';
import '../../../../domain/models/lesson.dart';
import '../../../../domain/models/sign.dart';

class LessonDetailViewModel extends ChangeNotifier {
  final LessonRepository lessonRepository;

  LessonDetailViewModel({required this.lessonRepository});

  Lesson? _lesson;
  Lesson? get lesson => _lesson;

  int _currentSignIndex = 0;
  int get currentSignIndex => _currentSignIndex;

  double _playbackSpeed = 1.0;
  double get playbackSpeed => _playbackSpeed;

  bool _isMirrorMode = false;
  bool get isMirrorMode => _isMirrorMode;

  bool _isCompleted = false;
  bool get isCompleted => _isCompleted;

  Sign? get currentSign {
    if (_lesson == null || _lesson!.signs.isEmpty) return null;
    if (_currentSignIndex >= 0 && _currentSignIndex < _lesson!.signs.length) {
      return _lesson!.signs[_currentSignIndex];
    }
    return _lesson!.signs.first;
  }

  int get totalSigns => _lesson?.signs.length ?? 0;
  bool get hasPrevious => _currentSignIndex > 0;
  bool get hasNext => _currentSignIndex < totalSigns - 1;

  void init(Lesson lesson) {
    _lesson = lesson;
    _currentSignIndex = 0;
    _isCompleted = lesson.isCompleted;
    _playbackSpeed = 1.0;
    _isMirrorMode = false;
    notifyListeners();
  }

  void toggleSpeed() {
    _playbackSpeed = _playbackSpeed == 1.0 ? 0.5 : 1.0;
    notifyListeners();
  }

  void toggleMirrorMode() {
    _isMirrorMode = !_isMirrorMode;
    notifyListeners();
  }

  void nextSign() {
    if (hasNext) {
      _currentSignIndex++;
      if (_lesson != null) {
        lessonRepository.saveLessonProgress(
          lessonId: _lesson!.id,
          lastSignIndex: _currentSignIndex,
          totalSigns: totalSigns,
          isCompleted: _isCompleted,
        );
      }
      notifyListeners();
    }
  }

  void previousSign() {
    if (hasPrevious) {
      _currentSignIndex--;
      if (_lesson != null) {
        lessonRepository.saveLessonProgress(
          lessonId: _lesson!.id,
          lastSignIndex: _currentSignIndex,
          totalSigns: totalSigns,
          isCompleted: _isCompleted,
        );
      }
      notifyListeners();
    }
  }

  Future<void> markCompleted() async {
    if (_lesson != null) {
      await lessonRepository.markLessonCompleted(_lesson!.id);
      _isCompleted = true;
      notifyListeners();
    }
  }
}

