import 'dart:typed_data';

import 'package:flutter/foundation.dart';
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
    await ensureProfile(nama: nama);
    await _syncLocalAccountData();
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
    String? avatarUrl;
    try {
      final profile = await _client
          .from('profiles')
          .select('nama, avatar_url')
          .eq('id', user.id)
          .maybeSingle();
      if (profile != null && profile['nama'] != null) {
        nama = profile['nama'].toString();
      }
      final rowAvatar = profile?['avatar_url']?.toString().trim() ?? '';
      if (rowAvatar.isNotEmpty) avatarUrl = rowAvatar;
    } catch (_) {
      nama = user.userMetadata?['nama']?.toString() ?? 'Pengguna Isyarat';
    }

    final userDto = UserDto(
      id: user.id,
      nama: nama,
      email: user.email ?? email,
      passwordHash: '',
      dibuatPada: user.createdAt,
      avatarUrl: avatarUrl,
    );

    await _storage.saveUser(userDto);
    await ensureProfile(nama: nama);
    await _syncLocalAccountData();
    return userDto;
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
    await _storage.clearSession();
  }

  /// Selaraskan cache lokal per akun (pelajaran selesai) dengan data
  /// Supabase milik pengguna yang baru masuk / mendaftar. Tanpa ini,
  /// cache lokal di perangkat ini masih berisi data akun sebelumnya,
  /// jadi akun baru langsung menampilkan progres akun lama. Server
  /// yang menang: kalau pengambilan data gagal (mis. offline), cache
  /// lokal dibiarkan apa adanya dan proses masuk tetap berhasil.
  Future<void> _syncLocalAccountData() async {
    try {
      final progress = await getUserProgress();
      final done = <String>{
        for (final entry in progress.entries)
          if (entry.value['selesai'] == true) entry.key,
      };
      await _storage.replaceCompletedLessonIds(done);
    } catch (_) {}
    // Progres per isyarat (17 Desember 2026): samakan cache lokal
    // isyarat selesai dengan tabel user_sign_progress milik pengguna
    // ini. Server yang menang; kalau tabelnya belum ada (SQL belum
    // di-run ulang) atau offline, cache lokal dibiarkan apa adanya.
    try {
      final signIds = await getCompletedSignIds();
      await _storage.replaceCompletedSignIds(signIds);
    } catch (_) {}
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

  static bool _looksLikeUuid(String value) {
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value);
  }

  /// ID baris lesson "Kuis Harian" di tabel lessons (seed
  /// supabase_schema_demo.sql, id 44444444-...): dipakai sebagai
  /// lesson_id hasil kuis harian, supaya INSERT tidak melanggar
  /// foreign key quiz_results.lesson_id -> lessons(id).
  /// Sebelumnya dipakai UUID kosong 00000000-... yang TIDAK ADA di
  /// tabel lessons, jadi INSERT hasil kuis harian selalu gagal (dan
  /// gagalnya ditelan catch diam-diam) — tidak ada baris kuis harian
  /// yang pernah tersimpan dan kartu Beranda tidak pernah menampilkan
  /// "Sudah selesai hari ini".
  /// Baris lesson ini wajib ada di database: jalankan ulang
  /// supabase_schema_demo.sql.
  static const String _dailyQuizLessonId =
      '44444444-4444-4444-4444-444444444444';

  Future<QuizResultDto> saveQuizResult(QuizResultDto result) async {
    final user = currentAuthUser;
    final lessonId = _looksLikeUuid(result.lessonId)
        ? result.lessonId
        : _dailyQuizLessonId;
    final payload = {
      'lesson_id': lessonId,
      'skor': result.skor,
      'total_soal': result.totalSoal,
      'jawaban_benar': result.jawabanBenar,
      'jawaban_salah': result.jawabanSalah,
      if (result.quizId != null) 'quiz_id': result.quizId,
      if (user != null) 'user_id': user.id,
    };

    // Jangan telan kegagalan simpan diam-diam: kegagalan INSERT
    // hasil kuis harian pernah tidak ketahuan dua ronde (lesson_id
    // UUID kosong melanggar FK). Log yang jelas + lempar lagi supaya
    // pemanggil tahu simpan gagal, bukan mengira sudah tersimpan.
    late final Map<String, dynamic> inserted;
    try {
      inserted = await _client
          .from('quiz_results')
          .insert(payload)
          .select()
          .single();
    } catch (e) {
      debugPrint(
        'saveQuizResult GAGAL (lessonId=$lessonId, quizId=${result.quizId}): $e',
      );
      rethrow;
    }

    return QuizResultDto(
      id: inserted['id'].toString(),
      lessonId: inserted['lesson_id'].toString(),
      skor: int.tryParse(inserted['skor'].toString()) ?? result.skor,
      totalSoal: int.tryParse(inserted['total_soal'].toString()) ?? result.totalSoal,
      waktu: inserted['created_at'].toString(),
      jawabanBenar:
          int.tryParse(inserted['jawaban_benar']?.toString() ?? '') ?? result.jawabanBenar,
      jawabanSalah:
          int.tryParse(inserted['jawaban_salah']?.toString() ?? '') ?? result.jawabanSalah,
      quizId: inserted['quiz_id']?.toString() ?? result.quizId,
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
        // quiz_id WAJIB dipetakan: kuis harian dikenali dari
        // quiz_id 'daily_quiz_1' — lesson_id-nya adalah UUID baris
        // lesson "Kuis Harian", bukan 'daily_quiz_1'. Sebelumnya
        // kolom ini dibuang di sini, jadi semua pengecekan kuis
        // harian (lessonId == 'daily_quiz_1') selalu gagal.
        quizId: map['quiz_id']?.toString(),
      );
    }).toList();
  }

  // --- 5. Profil pengguna (/profiles): identitas, bukan gamifikasi ---
  // (Redesain 10 Des 2026: XP/level/streak dihapus. Profil hanya berisi
  // identitas yang bisa diedit: foto, nama, nomor HP, jenis kelamin.
  // Email ditampilkan dari pendaftaran dan tidak bisa diubah.)

  /// Ambil baris profil pengguna yang sedang login.
  Future<Map<String, dynamic>?> getProfile() async {
    final user = currentAuthUser;
    if (user == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select('id, nama, email, avatar_url, phone, gender, created_at')
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row as Map);
    } catch (_) {
      return null;
    }
  }

  /// Pastikan baris profiles ada untuk pengguna yang sedang login.
  /// Kalau barisnya belum ada (misalnya trigger handle_new_user belum
  /// sempat membuatkan saat daftar), barisnya dibuat dulu (upsert)
  /// kalau belum ada.
  Future<void> ensureProfile({String? nama}) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      final existing = await _client
          .from('profiles')
          .select('id')
          .eq('id', user.id)
          .maybeSingle();
      if (existing != null) return;
      await _client.from('profiles').upsert({
        'id': user.id,
        'nama': nama ?? user.userMetadata?['nama']?.toString() ?? 'Pengguna Isyarat',
        'email': user.email ?? '',
      }, onConflict: 'id');
    } catch (_) {}
  }

  /// Perbarui data profil yang bisa diedit (nama, nomor HP, jenis
  /// kelamin, foto). Hanya kolom yang diisi yang diubah. Email tidak
  /// bisa diubah dari sini (ditampilkan saja dari pendaftaran).
  /// Mengembalikan true kalau penyimpanan berhasil.
  Future<bool> updateProfile({
    String? nama,
    String? phone,
    String? gender,
    String? avatarUrl,
  }) async {
    final user = currentAuthUser;
    if (user == null) return false;
    final data = <String, dynamic>{};
    if (nama != null) data['nama'] = nama;
    if (phone != null) data['phone'] = phone;
    if (gender != null) data['gender'] = gender;
    if (avatarUrl != null) data['avatar_url'] = avatarUrl;
    if (data.isEmpty) return true;
    try {
      await ensureProfile();
      await _client.from('profiles').update(data).eq('id', user.id);
      return true;
    } catch (e) {
      debugPrint('updateProfile gagal: $e');
      return false;
    }
  }

  /// Unggah foto profil ke Storage bucket 'avatars' (bucket publik
  /// yang dibuat manual di dashboard Supabase) dan kembalikan URL
  /// publiknya. Foto disimpan di server dengan nama unik per
  /// unggahan, jadi foto lama tidak tertimpa dan cache tidak
  /// menampilkan foto lama. Mengembalikan null kalau gagal.
  Future<String?> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = currentAuthUser;
    if (user == null) return null;
    try {
      final ext = fileName.contains('.')
          ? fileName.split('.').last.toLowerCase()
          : 'jpg';
      final safeExt =
          ['jpg', 'jpeg', 'png', 'webp'].contains(ext) ? ext : 'jpg';
      final contentType =
          safeExt == 'jpg' ? 'image/jpeg' : 'image/$safeExt';
      final path =
          '${user.id}/avatar_${DateTime.now().millisecondsSinceEpoch}.$safeExt';
      await _client.storage.from('avatars').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true,
            ),
          );
      return _client.storage.from('avatars').getPublicUrl(path);
    } catch (e) {
      debugPrint('uploadAvatar gagal: $e');
      return null;
    }
  }

  // --- 6. Bank soal kuis (/quiz_questions) ---

  /// Ambil soal kuis dari database. Satu bank soal dipakai kuis modul
  /// dan kuis harian, supaya soalnya tidak diulang-ulang di dua tempat.
  /// Filter dengan lessonId (UUID modul) atau modul ('Abjad'/'Angka'/
  /// 'Sapaan'); tanpa filter, semua soal dikembalikan.
  Future<List<Map<String, dynamic>>> getQuizQuestions({
    String? lessonId,
    String? modul,
  }) async {
    try {
      var query = _client.from('quiz_questions').select('*');
      if (lessonId != null && lessonId.isNotEmpty) {
        query = query.eq('lesson_id', lessonId);
      }
      if (modul != null && modul.isNotEmpty) {
        query = query.eq('modul', modul);
      }
      final data = await query.order('urutan', ascending: true);
      return (data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // --- 7. Progres belajar (/user_progress) ---

  Future<Map<String, Map<String, dynamic>>> getUserProgress() async {
    final user = currentAuthUser;
    if (user == null) return {};
    try {
      final data = await _client
          .from('user_progress')
          .select('*')
          .eq('user_id', user.id);
      final map = <String, Map<String, dynamic>>{};
      for (final item in (data as List)) {
        final row = Map<String, dynamic>.from(item as Map);
        map[row['lesson_id'].toString()] = row;
      }
      return map;
    } catch (_) {
      return {};
    }
  }

  Future<void> saveUserProgress({
    required String lessonId,
    required int persen,
    required bool selesai,
  }) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      await _client.from('user_progress').upsert({
        'user_id': user.id,
        'lesson_id': lessonId,
        'persen': persen.clamp(0, 100),
        'selesai': selesai,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id,lesson_id');
    } catch (_) {}
  }

  // --- 7b. Progres per isyarat (/user_sign_progress) ---
  // Satu baris = satu isyarat yang ditandai selesai oleh pengguna.
  // Persen modul dihitung dari jumlah baris ini per modul
  // (lihat LessonRepository), bukan lagi dari tombol modul.

  /// Id semua isyarat yang ditandai selesai oleh pengguna login.
  /// Melempar error kalau gagal (mis. tabel belum dibuat karena SQL
  /// belum di-run ulang) supaya pemanggil bisa membedakan "gagal
  /// ambil" dari "memang belum ada yang selesai".
  Future<Set<String>> getCompletedSignIds() async {
    final user = currentAuthUser;
    if (user == null) return {};
    final data = await _client
        .from('user_sign_progress')
        .select('sign_id')
        .eq('user_id', user.id);
    return {
      for (final item in (data as List))
        (item as Map)['sign_id'].toString(),
    };
  }

  /// Tandai satu isyarat selesai (tambah baris) atau batalkan
  /// (hapus baris). Melempar error kalau gagal; pemanggil yang
  /// memutuskan tampilan tetap memakai cache lokal atau tidak.
  Future<void> setSignCompleted({
    required String signId,
    required bool selesai,
  }) async {
    final user = currentAuthUser;
    if (user == null) return;
    if (selesai) {
      await _client.from('user_sign_progress').upsert({
        'user_id': user.id,
        'sign_id': signId,
      }, onConflict: 'user_id,sign_id');
    } else {
      await _client
          .from('user_sign_progress')
          .delete()
          .eq('user_id', user.id)
          .eq('sign_id', signId);
    }
  }

  // --- 8. Riwayat Penerjemah (/translation_history) ---

  Future<void> saveTranslationHistory({
    String? teksAsli,
    required String teksHasil,
  }) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      await _client.from('translation_history').insert({
        'user_id': user.id,
        if (teksAsli != null) 'teks_asli': teksAsli,
        'teks_hasil': teksHasil,
      });
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getTranslationHistory() async {
    final user = currentAuthUser;
    if (user == null) return [];
    try {
      final data = await _client
          .from('translation_history')
          .select('*')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(50);
      return (data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

}
