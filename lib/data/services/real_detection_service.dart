import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/models/prediction.dart';
import 'app_config.dart';
import 'gesture_detection_service.dart';

/// Hasil deteksi dari server deteksi isyarat asli.
class ServerDetectionResult {
  /// Prediksi label + confidence dari server.
  final Prediction prediction;

  /// 21 landmark tangan dari server (kosong kalau server tidak mengirim).
  final List<HandLandmark> landmarks;

  /// Jumlah tangan yang terdeteksi server.
  final int handsDetected;

  /// False untuk hasil server asli (true hanya dipakai mode simulasi lokal).
  final bool isSimulation;

  /// Pesan tambahan dari server.
  final String message;

  const ServerDetectionResult({
    required this.prediction,
    required this.landmarks,
    required this.handsDetected,
    this.isSimulation = false,
    this.message = '',
  });
}

/// Layanan deteksi isyarat lewat server asli (Tahap 3).
///
/// Kontrak server (jangan diubah di sini, dibuat Tahap 1):
/// - GET {baseUrl}/health -> {"status": "ok"}
/// - POST {baseUrl}/detect, multipart field "file" (JPEG) ->
///   {"label": "...", "confidence": 0.0-1.0, "is_simulation": false,
///    "hands_detected": int,
///    "landmarks": [{"x":..,"y":..,"z":..} x21 atau []],
///    "hands": [{"handedness": "Right", "landmarks": [...]}],
///    "message": "..."}
///
/// JUJUR — BATAS SERVER SAAT INI:
/// Server hanya bisa mendeteksi angka 1-5 dengan aturan hitung jari.
/// Huruf (A-Z) dan sapaan (mis. TERIMA KASIH, HALO) BELUM bisa dideteksi
/// server, jadi jangan klaim deteksi huruf/sapaan dari jalur ini.
class RealDetectionService {
  final String baseUrl;
  final Dio _dio;

  RealDetectionService({String? baseUrl, Dio? dio})
      : baseUrl = baseUrl ?? AppConfig.serverBaseUrl,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
              ),
            );

  /// Cek apakah server hidup: GET /health, timeout 5 detik.
  /// True hanya kalau status HTTP 200 dan body {"status": "ok"}.
  /// False untuk error apapun (server mati, timeout, respons aneh).
  /// Tidak pernah throw.
  Future<bool> ping() async {
    try {
      final response = await _dio
          .get('$baseUrl/health')
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return false;
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return data['status'] == 'ok';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Kirim satu frame JPEG ke server dan kembalikan hasilnya.
  ///
  /// - Return null kalau server error / tidak bisa dihubungi /
  ///   respons tidak bisa dibaca / tidak ada tangan terdeteksi
  ///   (hands_detected == 0 dan landmarks kosong).
  /// - Label "tidak dikenali" TETAP dikembalikan sebagai hasil
  ///   (bukan null), supaya UI bisa menampilkan "tidak dikenali".
  Future<ServerDetectionResult?> detectImage(Uint8List jpegBytes) async {
    final rinci = await detectImageDetailed(jpegBytes);
    return rinci.hasil;
  }

  /// Sama seperti detectImage, tapi membedakan dua sebab hasil kosong:
  /// serverGagal=true berarti server tidak bisa dihubungi / error,
  /// serverGagal=false dengan hasil null berarti server menjawab tapi
  /// tidak ada tangan yang terbaca. Dipakai live translate untuk
  /// berhenti jujur bila server putus berturut-turut.
  Future<({ServerDetectionResult? hasil, bool serverGagal})>
      detectImageDetailed(Uint8List jpegBytes) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          jpegBytes,
          filename: 'frame.jpg',
        ),
      });

      final response = await _dio.post(
        '$baseUrl/detect',
        data: formData,
      );

      if (response.statusCode != 200) {
        return (hasil: null, serverGagal: true);
      }
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        return (hasil: null, serverGagal: true);
      }

      final label = (data['label'] as String?)?.trim() ?? '';
      final confidence = (data['confidence'] as num?)?.toDouble() ?? 0.0;
      final handsDetected = (data['hands_detected'] as num?)?.toInt() ?? 0;
      final message = (data['message'] as String?) ?? '';
      final isSimulation = (data['is_simulation'] as bool?) ?? false;

      // Landmarks: pakai field "landmarks" dulu, fallback ke
      // tangan pertama di field "hands" kalau landmarks kosong.
      final landmarks = _parseLandmarks(data['landmarks']) ??
          _parseLandmarks(_firstHandLandmarks(data['hands'])) ??
          <HandLandmark>[];

      // Tidak ada tangan sama sekali -> server menjawab, bukan gagal.
      if (handsDetected == 0 && landmarks.isEmpty && label.isEmpty) {
        return (hasil: null, serverGagal: false);
      }
      if (label.isEmpty) return (hasil: null, serverGagal: false);

      return (
        hasil: ServerDetectionResult(
          prediction: Prediction(
            label: label,
            confidence: confidence,
            waktu: DateTime.now(),
          ),
          landmarks: landmarks,
          handsDetected: handsDetected,
          isSimulation: isSimulation,
          message: message,
        ),
        serverGagal: false,
      );
    } catch (_) {
      return (hasil: null, serverGagal: true);
    }
  }

  /// Ubah list mentah JSON jadi List<HandLandmark>, atau null kalau
  /// datanya bukan list / kosong / tidak bisa dibaca.
  static List<HandLandmark>? _parseLandmarks(dynamic raw) {
    if (raw is! List || raw.isEmpty) return null;
    final result = <HandLandmark>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final x = (item['x'] as num?)?.toDouble();
      final y = (item['y'] as num?)?.toDouble();
      if (x == null || y == null) continue;
      final z = (item['z'] as num?)?.toDouble();
      result.add(HandLandmark(x, y, z));
    }
    return result.isEmpty ? null : result;
  }

  /// Ambil landmarks tangan pertama dari field "hands" server.
  static dynamic _firstHandLandmarks(dynamic hands) {
    if (hands is List && hands.isNotEmpty) {
      final first = hands.first;
      if (first is Map) return first['landmarks'];
    }
    return null;
  }
}
