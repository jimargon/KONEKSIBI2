import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/lesson_dto.dart';
import '../models/quiz_result_dto.dart';
import '../models/sign_dto.dart';
import '../models/user_dto.dart';
import 'local_storage_service.dart';

/// Service Backend terpadu menggunakan Supabase
/// Menyediakan Autentikasi (GoTrue) dan Database (PostgREST)
/// Dilengkapi otomatis fallback ke cache offline (LocalStorageService)
class SupabaseService {
  final SupabaseClient _client;
  final LocalStorageService _storage;

  SupabaseService(this._client, this._storage);

  SupabaseClient get client => _client;

  // --- 1. Autentikasi Pengguna (GoTrue) ---

  User? get currentAuthUser => _client.auth.currentUser;
  bool get isAuthenticated => currentAuthUser != null;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  Future<UserDto> signUp({
    required String nama,
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'nama': nama},
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Pendaftaran gagal. Silakan coba kembali.');
    }

    final userDto = UserDto(
      id: user.id,
      nama: nama,
      email: user.email ?? email,
      passwordHash: '', // Dikelola aman oleh Supabase Auth
      dibuatPada: user.createdAt,
    );

    await _storage.saveUser(userDto);
    return userDto;
  }

  Future<UserDto> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Login gagal. Email atau kata sandi tidak cocok.');
    }

    // Ambil data profil dari public.profiles
    String nama = 'Pengguna Isyarat';
    try {
      final profile = await _client
          .from('profiles')
          .select('nama')
          .eq('id', user.id)
          .maybeSingle();
      if (profile != null && profile['nama'] != null) {
        nama = profile['nama'].toString();
      }
    } catch (_) {
      nama = user.userMetadata?['nama']?.toString() ?? 'Pengguna Isyarat';
    }

    final userDto = UserDto(
      id: user.id,
      nama: nama,
      email: user.email ?? email,
      passwordHash: '',
      dibuatPada: user.createdAt,
    );

    await _storage.saveUser(userDto);
    return userDto;
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
    await _storage.clearSession();
  }

  // --- 2. Materi Pelajaran (/lessons) & Cache Offline ---

  Future<List<LessonDto>> getLessons() async {
    try {
      final data = await _client
          .from('lessons')
          .select('*, signs(*)')
          .order('urutan', ascending: true);

      final lessons = (data as List)
          .map((item) => LessonDto.fromJson(item as Map<String, dynamic>))
          .toList();

      // Simpan ke cache lokal untuk akses offline
      await _storage.saveCachedLessons(lessons);
      return lessons;
    } catch (e) {
      // Fallback ke cache lokal jika offline
      final cached = _storage.getCachedLessons();
      if (cached != null && cached.isNotEmpty) {
        return cached;
      }
      rethrow;
    }
  }

  // --- 3. Kamus Isyarat (/signs) & Cache Offline ---

  Future<List<SignDto>> getSigns() async {
    try {
      final data = await _client
          .from('signs')
          .select('*')
          .order('label', ascending: true);

      final signs = (data as List)
          .map((item) => SignDto.fromJson(item as Map<String, dynamic>))
          .toList();

      // Simpan ke cache lokal untuk akses offline
      await _storage.saveCachedSigns(signs);
      return signs;
    } catch (e) {
      // Fallback ke cache lokal jika offline
      final cached = _storage.getCachedSigns();
      if (cached != null && cached.isNotEmpty) {
        return cached;
      }
      rethrow;
    }
  }

  // --- 4. Riwayat & Simpan Hasil Kuis (/quiz_results) ---

  Future<QuizResultDto> saveQuizResult(QuizResultDto result) async {
    final user = currentAuthUser;
    final payload = {
      'lesson_id': result.lessonId,
      'skor': result.skor,
      'total_soal': result.totalSoal,
      if (user != null) 'user_id': user.id,
    };

    final inserted = await _client
        .from('quiz_results')
        .insert(payload)
        .select()
        .single();

    return QuizResultDto(
      id: inserted['id'].toString(),
      lessonId: inserted['lesson_id'].toString(),
      skor: int.tryParse(inserted['skor'].toString()) ?? result.skor,
      totalSoal: int.tryParse(inserted['total_soal'].toString()) ?? result.totalSoal,
      waktu: inserted['created_at'].toString(),
    );
  }

  Future<List<QuizResultDto>> getQuizResults() async {
    final user = currentAuthUser;
    if (user == null) return [];

    final data = await _client
        .from('quiz_results')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return (data as List).map((item) {
      final map = item as Map<String, dynamic>;
      return QuizResultDto(
        id: map['id'].toString(),
        lessonId: map['lesson_id'].toString(),
        skor: int.tryParse(map['skor'].toString()) ?? 0,
        totalSoal: int.tryParse(map['total_soal'].toString()) ?? 0,
        waktu: map['created_at'].toString(),
      );
    }).toList();
  }
}

