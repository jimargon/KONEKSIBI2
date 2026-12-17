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

  // Progres per isyarat (17 Desember 2026): id isyarat modul ini
  // yang ditandai selesai. Modul selesai hanya kalau semua
  // isyaratnya selesai — bukan lagi satu tombol untuk seluruh modul.
  Set<String> _completedSignIds = {};

  bool get isCurrentSignCompleted =>
      currentSign != null && _completedSignIds.contains(currentSign!.id);

  int get completedSignCount => _lesson == null
      ? 0
      : _lesson!.signs.where((s) => _completedSignIds.contains(s.id)).length;

  bool get isCompleted =>
      totalSigns > 0 && completedSignCount == totalSigns;

  /// Persen modul saat ini, dibulatkan (1 dari 26 = 4%).
  int get modulePercent =>
      totalSigns > 0 ? ((completedSignCount / totalSigns) * 100).round() : 0;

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
    _completedSignIds = {};
    _playbackSpeed = 1.0;
    _isMirrorMode = false;
    notifyListeners();
    _loadCompletedSigns(lesson);
  }

  Future<void> _loadCompletedSigns(Lesson lesson) async {
    final ids = await lessonRepository.getCompletedSignIds();
    if (_lesson?.id != lesson.id) return;
    _completedSignIds = {
      for (final s in lesson.signs)
        if (ids.contains(s.id)) s.id,
    };
    // Modul lama berstatus selesai tapi baris per isyaratnya belum
    // ada (backfill SQL belum di-run): tampilkan semua selesai.
    if (lesson.isCompleted && _completedSignIds.isEmpty) {
      _completedSignIds = lesson.signs.map((s) => s.id).toSet();
    }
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

  // Pindah isyarat TIDAK mengubah progres. Sebelumnya tombol Lanjut
  // menulis persen (posisi/total) ke database, jadi sekadar
  // membuka-buka huruf menaikkan persen tanpa menandai apa pun.
  void nextSign() {
    if (hasNext) {
      _currentSignIndex++;
      notifyListeners();
    }
  }

  void previousSign() {
    if (hasPrevious) {
      _currentSignIndex--;
      notifyListeners();
    }
  }

  /// Tandai/batalkan isyarat yang sedang dibuka saja.
  /// Mengembalikan keadaan barunya (true = selesai).
  Future<bool> toggleCurrentSignCompleted() async {
    final lesson = _lesson;
    final sign = currentSign;
    if (lesson == null || sign == null) return false;
    final nowDone = await lessonRepository.toggleSignCompleted(
      lesson: lesson,
      sign: sign,
    );
    if (nowDone) {
      _completedSignIds.add(sign.id);
    } else {
      _completedSignIds.remove(sign.id);
    }
    notifyListeners();
    return nowDone;
  }
}

