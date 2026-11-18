import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import '../models/lesson_dto.dart';
import '../models/quiz_result_dto.dart';
import '../models/sign_dto.dart';
import '../models/user_dto.dart';
import 'app_config.dart';

/// Exception khusus komunikasi API Isyarat dengan pesan ramah pengguna
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class NetworkException extends ApiException {
  const NetworkException([String message = 'Koneksi internet bermasalah. Silakan periksa jaringan Anda.'])
      : super(message, null);
}

/// Klien HTTP Dio untuk komunikasi dengan MockAPI (PRD Isyarat Bagian 11)
class ApiClient {
  final Dio _dio;
  final String baseUrl;

  ApiClient({
    Dio? dio,
    String? baseUrl,
  })  : baseUrl = baseUrl ?? AppConfig.defaultMockApiBaseUrl,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? AppConfig.defaultMockApiBaseUrl,
                connectTimeout: AppConfig.connectTimeout,
                receiveTimeout: AppConfig.receiveTimeout,
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    _setupInterceptors();
  }

  void _setupInterceptors() {
    // Interceptor untuk satu kali percobaan ulang (retry) jika terjadi kegagalan jaringan
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (DioException err, ErrorInterceptorHandler handler) async {
          final requestOptions = err.requestOptions;
          final retryCount = requestOptions.extra['retry_count'] ?? 0;

          if (retryCount < 1 && _isNetworkError(err)) {
            requestOptions.extra['retry_count'] = retryCount + 1;
            try {
              final response = await _dio.fetch(requestOptions);
              return handler.resolve(response);
            } catch (e) {
              return handler.next(err);
            }
          }
          return handler.next(err);
        },
      ),
    );
  }

  bool _isNetworkError(DioException err) {
    return err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError;
  }

  /// Utilitas hashing kata sandi dengan SHA-256 (PRD F1: crypto)
  static String hashPassword(String plainPassword) {
    final bytes = utf8.encode(plainPassword);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // --- Endpoints: /users (Autentikasi & Akun) ---

  /// Mendaftarkan pengguna baru (POST /users)
  Future<UserDto> registerUser({
    required String nama,
    required String email,
    required String password,
  }) async {
    try {
      final hashedPassword = hashPassword(password);
      final payload = {
        'nama': nama,
        'email': email.trim().toLowerCase(),
        'passwordHash': hashedPassword,
        'dibuatPada': DateTime.now().toIso8601String(),
      };

      final response = await _dio.post('/users', data: payload);
      if (response.data is Map<String, dynamic>) {
        return UserDto.fromJson(response.data as Map<String, dynamic>);
      }
      throw const ApiException('Gagal memproses respons pendaftaran pengguna.');
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Memvalidasi login dengan mencari akun berdasarkan email dan mencocokkan passwordHash (GET /users)
  Future<UserDto> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final hashedPassword = hashPassword(password);

      final response = await _dio.get(
        '/users',
        queryParameters: {'email': normalizedEmail},
      );

      if (response.data is List) {
        final users = (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map((u) => UserDto.fromJson(u))
            .toList();

        final matchedUser = users.firstWhere(
          (u) => u.email.toLowerCase() == normalizedEmail && u.passwordHash == hashedPassword,
          orElse: () => throw const ApiException('Email atau kata sandi tidak cocok.', 401),
        );

        return matchedUser;
      }
      throw const ApiException('Format data pengguna tidak valid.');
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  // --- Endpoints: /lessons (Materi Belajar) ---

  /// Mengambil daftar semua pelajaran (GET /lessons)
  Future<List<LessonDto>> getLessons() async {
    try {
      final response = await _dio.get('/lessons');
      if (response.data is List) {
        return (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map((item) => LessonDto.fromJson(item))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  // --- Endpoints: /signs (Kamus Isyarat) ---

  /// Mengambil semua entri kamus isyarat (GET /signs)
  Future<List<SignDto>> getSigns() async {
    try {
      final response = await _dio.get('/signs');
      if (response.data is List) {
        return (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map((item) => SignDto.fromJson(item))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  // --- Endpoints: /results (Hasil Kuis) ---

  /// Menyimpan hasil kuis (POST /results)
  Future<QuizResultDto> saveQuizResult(QuizResultDto result) async {
    try {
      final response = await _dio.post('/results', data: result.toJson());
      if (response.data is Map<String, dynamic>) {
        return QuizResultDto.fromJson(response.data as Map<String, dynamic>);
      }
      throw const ApiException('Gagal menyimpan hasil kuis.');
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  /// Mengambil riwayat hasil kuis (GET /results)
  Future<List<QuizResultDto>> getQuizResults() async {
    try {
      final response = await _dio.get('/results');
      if (response.data is List) {
        return (response.data as List)
            .whereType<Map<String, dynamic>>()
            .map((item) => QuizResultDto.fromJson(item))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  ApiException _handleDioError(DioException e) {
    if (_isNetworkError(e)) {
      return const NetworkException();
    }
    final status = e.response?.statusCode;
    if (status == 404) {
      return const ApiException('Data tidak ditemukan.', 404);
    } else if (status == 401) {
      return const ApiException('Sesi tidak valid atau autentikasi gagal.', 401);
    } else if (status != null && status >= 500) {
      return ApiException('Terjadi kendala pada server ($status). Silakan coba lagi nanti.', status);
    }
    return ApiException(e.message ?? 'Terjadi kesalahan pada permintaan data.', status);
  }
}

