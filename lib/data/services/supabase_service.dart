import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/lesson_dto.dart';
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

    // Ambil data profil dari public.profil
    String nama = 'Pengguna Isyarat';
    String? avatarUrl;
    try {
      final profile = await _client
          .from('profil')
          .select('nama, foto_url')
          .eq('id_pengguna', user.id)
          .maybeSingle();
      if (profile != null && profile['nama'] != null) {
        nama = profile['nama'].toString();
      }
      final rowAvatar = profile?['foto_url']?.toString().trim() ?? '';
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

  /// Kirim tautan reset kata sandi ke email pengguna lewat
  /// Supabase Auth (17 Desember 2026, keputusan Azis: "Lupa Kata
  /// Sandi?" dibuat berfungsi sungguhan). Di web, tautan email
  /// diarahkan kembali ke alamat situs aplikasi yang sedang dibuka
  /// (origin halaman), supaya pengguna mendarat lagi di aplikasi
  /// dan formulir kata sandi baru bisa ditampilkan. Alamat itu
  /// harus terdaftar di Authentication -> URL Configuration ->
  /// Redirect URLs pada dashboard Supabase (tambahkan
  /// https://koneksibi.vercel.app/**); kalau tidak, Supabase
  /// memakai Site URL dan tautan bisa mendarat di alamat lain.
  /// Token tautan ditangkap web/index.html dan sesi pemulihannya
  /// ditegakkan di main.dart (alur implicit, bisa dibuka di
  /// browser mana pun).
  Future<void> sendPasswordResetEmail({required String email}) async {
    await _client.auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      redirectTo: kIsWeb ? '${Uri.base.origin}/' : null,
    );
  }

  /// Simpan kata sandi baru setelah pengguna membuka tautan reset
  /// dari email (sesi pemulihan sudah aktif). Setelah tersimpan,
  /// data pengguna disegarkan ke cache lokal seperti saat masuk,
  /// supaya Beranda langsung menampilkan nama/foto yang benar.
  Future<UserDto> updatePasswordAfterRecovery({
    required String newPassword,
  }) async {
    final response = await _client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    final user = response.user ?? currentAuthUser;
    if (user == null) {
      throw const AuthException(
        'Sesi reset tidak ditemukan. Minta tautan reset baru.',
      );
    }

    String nama = user.userMetadata?['nama']?.toString() ?? 'Pengguna Isyarat';
    String? avatarUrl;
    try {
      final profile = await _client
          .from('profil')
          .select('nama, foto_url')
          .eq('id_pengguna', user.id)
          .maybeSingle();
      if (profile != null && profile['nama'] != null) {
        nama = profile['nama'].toString();
      }
      final rowAvatar = profile?['foto_url']?.toString().trim() ?? '';
      if (rowAvatar.isNotEmpty) avatarUrl = rowAvatar;
    } catch (_) {}

    final userDto = UserDto(
      id: user.id,
      nama: nama,
      email: user.email ?? '',
      passwordHash: '',
      dibuatPada: user.createdAt,
      avatarUrl: avatarUrl,
    );

    await _storage.saveUser(userDto);
    await ensureProfile(nama: nama);
    await _syncLocalAccountData();
    return userDto;
  }

  /// Selaraskan cache lokal per akun (isyarat selesai) dengan data
  /// Supabase milik pengguna yang baru masuk / mendaftar. Tanpa ini,
  /// cache lokal di perangkat ini masih berisi data akun sebelumnya,
  /// jadi akun baru langsung menampilkan progres akun lama. Server
  /// yang menang: kalau pengambilan data gagal (mis. offline), cache
  /// lokal dibiarkan apa adanya dan proses masuk tetap berhasil.
  Future<void> _syncLocalAccountData() async {
    // Progres per isyarat (17 Desember 2026): samakan cache lokal
    // isyarat selesai dengan tabel progres_isyarat_pengguna milik pengguna
    // ini. Server yang menang; kalau tabelnya belum ada (SQL belum
    // di-run ulang) atau offline, cache lokal dibiarkan apa adanya.
    try {
      final signIds = await getCompletedSignIds();
      await _storage.replaceCompletedSignIds(signIds);
    } catch (_) {}
  }

  // --- 2. Materi Pelajaran (tabel modul) & Cache Offline ---

  Future<List<LessonDto>> getLessons() async {
    try {
      final data = await _client
          .from('modul')
          .select('*, isyarat(*)')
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

  // --- 3. Kamus Isyarat (tabel isyarat) & Cache Offline ---

  Future<List<SignDto>> getSigns() async {
    try {
      final data = await _client
          .from('isyarat')
          .select('*')
          .order('nama', ascending: true);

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

  // Hasil kuis TIDAK disimpan lagi (17 Desember 2026): tabel
  // quiz_results dihapus atas keputusan Azis. Skor kuis hanya tampil
  // di layar hasil sesi itu; tidak ada status "sudah selesai hari
  // ini" dan tidak ada catatan skor lama.

  // --- 4. Profil pengguna (tabel profil): identitas, bukan gamifikasi ---
  // (Redesain 10 Des 2026: XP/level/streak dihapus. Profil hanya berisi
  // identitas yang bisa diedit: foto, nama, nomor HP, jenis kelamin.
  // Email ditampilkan dari pendaftaran dan tidak bisa diubah.)

  /// Ambil baris profil pengguna yang sedang login.
  Future<Map<String, dynamic>?> getProfile() async {
    final user = currentAuthUser;
    if (user == null) return null;
    try {
      final row = await _client
          .from('profil')
          .select('id_pengguna, nama, email, foto_url, nomor_hp, jenis_kelamin, dibuat_pada')
          .eq('id_pengguna', user.id)
          .maybeSingle();
      if (row == null) return null;
      return Map<String, dynamic>.from(row as Map);
    } catch (_) {
      return null;
    }
  }

  /// Pastikan baris profil ada untuk pengguna yang sedang login.
  /// Kalau barisnya belum ada (misalnya trigger buat_profil_pengguna_baru belum
  /// sempat membuatkan saat daftar), barisnya dibuat dulu (upsert)
  /// kalau belum ada.
  Future<void> ensureProfile({String? nama}) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      final existing = await _client
          .from('profil')
          .select('id_pengguna')
          .eq('id_pengguna', user.id)
          .maybeSingle();
      if (existing != null) return;
      await _client.from('profil').upsert({
        'id_pengguna': user.id,
        'nama': nama ?? user.userMetadata?['nama']?.toString() ?? 'Pengguna Isyarat',
        'email': user.email ?? '',
      }, onConflict: 'id_pengguna');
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
    bool hapusFoto = false,
  }) async {
    final user = currentAuthUser;
    if (user == null) return false;
    final data = <String, dynamic>{};
    if (nama != null) data['nama'] = nama;
    if (phone != null) data['nomor_hp'] = phone;
    if (gender != null) data['jenis_kelamin'] = gender;
    if (hapusFoto) {
      data['foto_url'] = null;
    } else if (avatarUrl != null) {
      data['foto_url'] = avatarUrl;
    }
    if (data.isEmpty) return true;
    try {
      await ensureProfile();
      await _client.from('profil').update(data).eq('id_pengguna', user.id);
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

  /// Hapus foto profil (keputusan Azis 18 Des 2026): file di bucket
  /// 'avatars' dihapus, lalu foto_url di tabel profil dikosongkan.
  /// Akun dan progres belajar tidak berubah. Mengembalikan true
  /// kalau berhasil; kalau gagal, foto_url tidak diubah.
  Future<bool> deleteAvatar(String avatarUrl) async {
    final user = currentAuthUser;
    if (user == null) return false;
    try {
      // Path file diambil dari URL publik:
      // .../storage/v1/object/public/avatars/<id_pengguna>/avatar_....jpg
      const marker = '/avatars/';
      final idx = avatarUrl.indexOf(marker);
      if (idx >= 0) {
        final path = Uri.decodeComponent(
          avatarUrl.substring(idx + marker.length).split('?').first,
        );
        if (path.isNotEmpty) {
          await _client.storage.from('avatars').remove([path]);
        }
      }
      await _client
          .from('profil')
          .update({'foto_url': null})
          .eq('id_pengguna', user.id);
      return true;
    } catch (e) {
      debugPrint('deleteAvatar gagal: $e');
      return false;
    }
  }

  // --- 5. Bank soal kuis (tabel soal_kuis) ---

  /// Ambil soal kuis dari database. Satu bank soal dipakai kuis modul
  /// dan kuis harian, supaya soalnya tidak diulang-ulang di dua tempat.
  /// Filter dengan lessonId (UUID modul) atau modul ('Abjad'/'Angka'/
  /// 'Sapaan'); tanpa filter, semua soal dikembalikan.
  Future<List<Map<String, dynamic>>> getQuizQuestions({
    String? lessonId,
    String? modul,
  }) async {
    try {
      var query = _client.from('soal_kuis').select('*');
      if (lessonId != null && lessonId.isNotEmpty) {
        query = query.eq('id_modul', lessonId);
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

  // --- 6. Progres per isyarat (tabel progres_isyarat_pengguna) ---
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
        .from('progres_isyarat_pengguna')
        .select('id_isyarat')
        .eq('id_pengguna', user.id);
    return {
      for (final item in (data as List))
        (item as Map)['id_isyarat'].toString(),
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
      await _client.from('progres_isyarat_pengguna').upsert({
        'id_pengguna': user.id,
        'id_isyarat': signId,
      }, onConflict: 'id_pengguna,id_isyarat');
    } else {
      await _client
          .from('progres_isyarat_pengguna')
          .delete()
          .eq('id_pengguna', user.id)
          .eq('id_isyarat', signId);
    }
  }

  // --- 7. Riwayat kuis (tabel riwayat_kuis, 21 Desember 2026) ---
  // Satu baris = satu kuis selesai. Hanya catatan skor untuk
  // ditampilkan di Profil; TIDAK mengubah persen modul.

  Future<void> saveQuizHistory({
    required String jenisKuis,
    required int skorBenar,
    required int totalSoal,
  }) async {
    final user = currentAuthUser;
    if (user == null || totalSoal <= 0) return;
    await _client.from('riwayat_kuis').insert({
      'id_pengguna': user.id,
      'jenis_kuis': jenisKuis,
      'skor_benar': skorBenar,
      'total_soal': totalSoal,
    });
  }

  /// Riwayat kuis pengguna login, terbaru dulu. [limit] null = semua.
  Future<List<Map<String, dynamic>>> getQuizHistory({int? limit}) async {
    final user = currentAuthUser;
    if (user == null) return [];
    var query = _client
        .from('riwayat_kuis')
        .select('*')
        .eq('id_pengguna', user.id)
        .order('dibuat_pada', ascending: false);
    final data = limit == null ? await query : await query.limit(limit);
    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  // Riwayat terjemahan TIDAK disimpan lagi (17 Desember 2026):
  // tabel translation_history dihapus atas keputusan Azis, dan UI
  // riwayat di halaman Penerjemah ikut dihilangkan.
}
