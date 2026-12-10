import 'package:flutter/material.dart';
import '../../../../data/repositories/dictionary_repository.dart';
import '../../../../domain/models/sign.dart';

class SignDetailViewModel extends ChangeNotifier {
  final DictionaryRepository dictionaryRepository;

  SignDetailViewModel({required this.dictionaryRepository});

  Sign? _sign;
  Sign? get sign => _sign;

  bool _isMirrored = false;
  bool get isMirrored => _isMirrored;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  String _speed = '1.0x';
  String get speed => _speed;

  String _perspective = 'Sudut Depan';
  String get perspective => _perspective;

  bool get isBookmarked => _sign != null && dictionaryRepository.isBookmarked(_sign!.id);

  void init(Sign sign) {
    _sign = sign;
    _isMirrored = false;
    _isPlaying = false;
    _speed = '1.0x';
    _perspective = 'Sudut Depan';
    notifyListeners();
  }

  void toggleMirror() {
    _isMirrored = !_isMirrored;
    notifyListeners();
  }

  /// Atur status putar/jeda secara eksplisit (bukan toggle): dipakai
  /// pemutar video supaya tombol play di bilah bawah, ketukan pada
  /// video, dan putar-otomatis semuanya membaca/mengubah satu status
  /// yang sama.
  void setPlaying(bool value) {
    if (_isPlaying == value) return;
    _isPlaying = value;
    notifyListeners();
  }

  void setSpeed(String speed) {
    _speed = speed;
    notifyListeners();
  }

  void setPerspective(String angle) {
    _perspective = angle;
    notifyListeners();
  }

  Future<void> toggleBookmark() async {
    if (_sign != null) {
      await dictionaryRepository.toggleBookmark(_sign!.id);
      notifyListeners();
    }
  }
}

