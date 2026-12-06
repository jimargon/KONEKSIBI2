import 'package:flutter_tts/flutter_tts.dart';

/// Suara sungguhan (text-to-speech) lewat plugin flutter_tts — di Web memakai
/// SpeechSynthesis bawaan browser, di Android memakai mesin TTS ponsel.
///
/// Sebelumnya "Dengarkan Kata" di pelajaran dan "Bicara (TTS)" di Penerjemah
/// cuma delay simulasi 1,2 detik tanpa suara sama sekali, lalu tombolnya
/// menampilkan SnackBar seolah-olah audio sudah diputar.
///
/// `speak` mengembalikan true hanya kalau suara benar-benar diputar; kalau
/// teks kosong atau TTS tidak tersedia di perangkat ini, mengembalikan false
/// supaya pemanggil menampilkan keterangan jujur ("Suara belum tersedia"),
/// bukan pura-pura bersuara.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _initTried = false;
  bool _ready = false;

  /// true kalau TTS berhasil disiapkan di perangkat ini.
  Future<bool> get isAvailable async {
    if (_initTried) return _ready;
    _initTried = true;
    try {
      await _tts.setLanguage('id-ID');
      await _tts.setSpeechRate(0.5);
      await _tts.setPitch(1.0);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// Membacakan [text]. Mengembalikan true kalau suara benar-benar diputar.
  Future<bool> speak(String text) async {
    final value = text.trim();
    if (value.isEmpty || value == '...') return false;
    if (!await isAvailable) return false;
    try {
      await _tts.stop();
      final result = await _tts.speak(value);
      return result == 1;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
