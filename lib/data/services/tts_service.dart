import 'dart:async';

import 'package:flutter/foundation.dart';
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
///
/// Ronde 7: `isAvailable` dulu positif palsu — di Web setter-setter
/// (setLanguage/setSpeechRate/setPitch) tidak melempar walau browser tidak
/// punya suara sama sekali, dan `speak()` mengembalikan 1 begitu ucapan
/// diterima `speechSynthesis`, bukan berarti terdengar. Sekarang ketersediaan
/// diperiksa dari daftar suara sungguhan (getVoices): kalau kosong, TTS
/// dianggap tidak tersedia dan pemanggil menampilkan toast jujur.
class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _initTried = false;
  bool _ready = false;
  bool _handlersSet = false;

  /// true kalau suara sedang dibacakan (diperbarui lewat handler
  /// mulai/selesai/gagal dari plugin). Pemanggil bisa mendengarkan ini
  /// untuk menampilkan status "Membacakan..." dan supaya gagal
  /// diam-diam terlihat.
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  /// Pesan galat terakhir dari mesin TTS (null kalau tidak ada).
  String? lastError;

  void _setHandlers() {
    if (_handlersSet) return;
    _handlersSet = true;
    _tts.setStartHandler(() {
      speaking.value = true;
    });
    _tts.setCompletionHandler(() {
      speaking.value = false;
    });
    _tts.setCancelHandler(() {
      speaking.value = false;
    });
    _tts.setErrorHandler((msg) {
      speaking.value = false;
      lastError = msg;
    });
  }

  /// true kalau TTS berhasil disiapkan DAN perangkat ini punya suara.
  Future<bool> get isAvailable async {
    if (_initTried) return _ready;
    _initTried = true;
    try {
      _setHandlers();
      await _tts.setLanguage('id-ID');
      await _tts.setSpeechRate(0.5);
      await _tts.setPitch(1.0);
      // Daftar suara dimuat async oleh browser (event voiceschanged):
      // getVoices() bisa kosong di panggilan pertama walau suara ada.
      // Panaskan dulu, lalu coba sekali lagi setelah jeda singkat.
      var voices = await _tts.getVoices;
      if (voices.isEmpty) {
        await Future.delayed(const Duration(milliseconds: 600));
        voices = await _tts.getVoices;
      }
      if (voices.isEmpty) {
        // Tidak ada suara sama sekali di perangkat ini — jangan mengaku
        // tersedia. Di browser cloud/headless daftar voices kosong dan
        // speak() "berhasil" tanpa suara.
        _ready = false;
        return _ready;
      }
      // Pakai suara Indonesia kalau ada.
      try {
        Map<String, dynamic>? idVoice;
        for (final v in voices) {
          if (v is Map) {
            final locale = v['locale']?.toString() ?? '';
            if (locale.toLowerCase().startsWith('id')) {
              idVoice = Map<String, dynamic>.from(v);
              break;
            }
          }
        }
        if (idVoice != null && idVoice['name'] != null) {
          await _tts.setVoice({
            'name': idVoice['name'].toString(),
            'locale': (idVoice['locale'] ?? 'id-ID').toString(),
          });
        }
      } catch (_) {}
      _ready = true;
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// Membacakan [text]. Mengembalikan true kalau suara benar-benar mulai
  /// diputar. Setelah speak() dikirim, ditunggu sebentar sinyal mulai dari
  /// plugin (maks. ~1,2 detik): kalau yang datang duluan sinyal galat,
  /// kembalikan false supaya pemanggil menampilkan keterangan jujur.
  /// Kalau tidak ada sinyal mulai maupun galat (mis. kata sangat pendek
  /// sudah selesai sebelum dicek), hasil 1 dari speak() diterima.
  Future<bool> speak(String text) async {
    final value = text.trim();
    if (value.isEmpty || value == '...') return false;
    if (!await isAvailable) return false;
    try {
      lastError = null;
      await _tts.stop();
      final result = await _tts.speak(value);
      if (result != 1) return false;
      for (var i = 0; i < 12; i++) {
        if (lastError != null) return false;
        if (speaking.value) return true;
        await Future.delayed(const Duration(milliseconds: 100));
      }
      return lastError == null;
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
