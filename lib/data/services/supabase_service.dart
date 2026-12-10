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
    await ensureProfile(nama: nama);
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
  /// yang pernah tersimpan, kartu Beranda tidak pernah menampilkan
  /// "Sudah selesai hari ini", pengulangan kuis harian selalu dapat
  /// XP penuh, dan kuis harian tidak pernah muncul di notifikasi.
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

  // --- 5. Profil pengguna (/profiles): XP, level, streak ---

  /// Level dari total XP: tiap 100 XP naik 1 level.
  /// XP 0-99 = level 1, 100-199 = level 2, dan seterusnya.
  /// Rumus ini sama dengan fungsi hitung_level_dari_xp di database.
  static int levelForXp(int xp) => 1 + (xp < 0 ? 0 : xp) ~/ 100;

  /// Ambil baris profil pengguna yang sedang login.
  /// Akun baru: level 1, xp 0, streak 0 (sesuai default database).
  Future<Map<String, dynamic>?> getProfile() async {
    final user = currentAuthUser;
    if (user == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select('id, nama, email, level, xp, streak, progres')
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
  /// sempat membuatkan saat daftar), update XP/streak di recordStudyDay
  /// tidak mengubah apa pun karena tidak ada baris yang di-update —
  /// dan kegagalan itu tidak terlihat karena ditelan catch. Jadi di
  /// sini barisnya dibuat dulu (upsert) kalau belum ada.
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
        'level': 1,
        'xp': 0,
        'streak': 0,
        'progres': <String, dynamic>{},
      }, onConflict: 'id');
    } catch (_) {}
  }

  /// Catat satu hari belajar + tambah XP (boleh 0).
  /// Streak: +1 kalau belajar di hari berikutnya secara berturut-turut,
  /// tetap kalau sudah belajar hari ini, kembali ke 1 kalau ada hari
  /// yang terlewat. Tanggal belajar terakhir disimpan di kolom progres.
  ///
  /// Jalur cepat: satu panggilan RPC atomik `tambah_xp` (baca + tambah +
  /// streak + tulis dalam satu round trip). Sebelumnya fungsi ini
  /// melakukan loop baca-update-verifikasi-ulangi (sampai 7 kali
  /// bolak-balik) — itu salah satu penyebab layar hasil kuis lambat
  /// ~15 detik. Kalau fungsi RPC belum ada di database (Azis belum
  /// menjalankan ulang supabase_schema_demo.sql), dipakai jalur
  /// cadangan: satu baca + satu tulis, tanpa loop verifikasi
  /// (aturan RLS yang dulu memblokir tulis diam-diam sudah diperbaiki).
  /// 'saved' = 1 kalau XP di database benar-benar sudah naik.
  Future<Map<String, int>> recordStudyDay({int xpToAdd = 0}) async {
    final user = currentAuthUser;
    if (user == null) return {'xp': 0, 'level': 1, 'streak': 0, 'saved': 0};
    await ensureProfile();
    // Simpan streak ke cache lokal juga: Beranda menampilkan cache ini
    // sebagai cadangan sebelum fetchLessons selesai — sebelumnya cache
    // tidak pernah diperbarui oleh recordStudyDay, jadi Beranda sempat
    // menampilkan streak basi (1 Hari) padahal hasil kuis dan Profil
    // sudah 2 Hari.
    // Rekor (best_streak) ikut dijaga di cache yang sama: rekor tidak
    // pernah turun — hanya naik kalau streak saat ini (atau angka
    // best_streak dari database) melampauinya (ronde 10: sebelumnya
    // tidak ada rekor tersimpan di mana pun, Profil menampilkan
    // "Rekor" = streak saat ini).
    Future<void> cacheStreak(int streak, {int? bestStreak}) async {
      try {
        await _storage.setDailyStreak(streak);
        var best = _storage.getBestStreak();
        if (streak > best) best = streak;
        if (bestStreak != null && bestStreak > best) best = bestStreak;
        await _storage.setBestStreak(best);
      } catch (_) {}
    }
    try {
      final res = await _client.rpc('tambah_xp', params: {'p_xp': xpToAdd});
      if (res is List && res.isNotEmpty) {
        final row = res.first as Map<String, dynamic>;
        final streak = int.tryParse(row['streak']?.toString() ?? '') ?? 0;
        // Kolom best_streak hanya ada kalau SQL ronde 10 sudah
        // dijalankan ulang; kalau belum, nilainya null dan cache
        // memakai streak saat ini sebagai rekor sementara.
        final bestStreak =
            int.tryParse(row['best_streak']?.toString() ?? '');
        await cacheStreak(streak, bestStreak: bestStreak);
        return {
          'xp': int.tryParse(row['xp']?.toString() ?? '') ?? 0,
          'level': int.tryParse(row['level']?.toString() ?? '') ?? 1,
          'streak': streak,
          'bestStreak': bestStreak ?? streak,
          'saved': 1,
        };
      }
      debugPrint('recordStudyDay: RPC tambah_xp tidak mengembalikan baris.');
    } catch (e) {
      debugPrint('recordStudyDay: RPC tambah_xp gagal, pakai jalur cadangan: $e');
    }
    try {
      final profile = await getProfile();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      var xp = int.tryParse(profile?['xp']?.toString() ?? '0') ?? 0;
      var streak = int.tryParse(profile?['streak']?.toString() ?? '0') ?? 0;
      final progres = profile?['progres'] is Map
          ? Map<String, dynamic>.from(profile!['progres'] as Map)
          : <String, dynamic>{};
      final lastStr = progres['last_study_date']?.toString();
      final last = lastStr == null ? null : DateTime.tryParse(lastStr);
      final lastDay =
          last == null ? null : DateTime(last.year, last.month, last.day);
      if (lastDay == null || today.difference(lastDay).inDays > 1) {
        streak = 1;
      } else if (today.difference(lastDay).inDays == 1) {
        streak = streak + 1;
      }
      // Jalur cadangan ini dipakai kalau RPC tambah_xp belum ada di
      // database (SQL belum dijalankan ulang): rekor dijaga di sini
      // dengan aturan yang sama seperti di fungsi RPC (ronde 10).
      final oldBest =
          int.tryParse(progres['best_streak']?.toString() ?? '') ?? 0;
      final bestStreak = streak > oldBest ? streak : oldBest;
      xp = xp + xpToAdd;
      progres['last_study_date'] = today.toIso8601String();
      progres['best_streak'] = bestStreak;
      await _client.from('profiles').update({
        'xp': xp,
        'level': levelForXp(xp),
        'streak': streak,
        'progres': progres,
      }).eq('id', user.id);
      await cacheStreak(streak, bestStreak: bestStreak);
      return {
        'xp': xp,
        'level': levelForXp(xp),
        'streak': streak,
        'bestStreak': bestStreak,
        'saved': 1,
      };
    } catch (e) {
      debugPrint('recordStudyDay: jalur cadangan gagal: $e');
      final current = await getProfile();
      final streak =
          int.tryParse(current?['streak']?.toString() ?? '0') ?? 0;
      await cacheStreak(streak);
      return {
        'xp': int.tryParse(current?['xp']?.toString() ?? '0') ?? 0,
        'level': int.tryParse(current?['level']?.toString() ?? '1') ?? 1,
        'streak': streak,
        'bestStreak': _storage.getBestStreak(),
        'saved': 0,
      };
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

  // --- 7. Lencana (/badges, /user_badges) ---

  Future<List<Map<String, dynamic>>> getBadges() async {
    try {
      final data = await _client.from('badges').select('*').order('nama');
      return (data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Nama lencana yang sudah didapat pengguna yang sedang login.
  Future<Set<String>> getUserBadgeNames() async {
    final user = currentAuthUser;
    if (user == null) return {};
    try {
      final data = await _client
          .from('user_badges')
          .select('badges(nama)')
          .eq('user_id', user.id);
      final names = <String>{};
      for (final item in (data as List)) {
        final badge = (item as Map)['badges'];
        if (badge is Map && badge['nama'] != null) {
          names.add(badge['nama'].toString());
        }
      }
      return names;
    } catch (_) {
      return {};
    }
  }

  /// Beri lencana ke pengguna (sekali saja; kalau sudah punya, diam).
  /// Mengembalikan true kalau lencana ini BARU didapat (belum pernah
  /// ada sebelumnya), false kalau sudah pernah didapat atau gagal.
  /// Pemanggil memakai nilai ini untuk menampilkan "Lencana terbuka"
  /// dan notifikasi — hanya untuk yang baru, bukan yang sudah pernah.
  ///
  /// Satu upsert (bukan pilih-pilih-insert): `onConflict` + abaikan
  /// duplikat, jadi satu lencana cuma 2 panggilan (cari id lencana +
  /// upsert) dan tidak bisa ganda walau diketuk dua kali. Butuh batas
  /// unik (user_id, badge_id) di tabel user_badges — dibuat di
  /// supabase_schema_demo.sql (bagian PERBAIKAN RONDE 4).
  Future<bool> awardBadge(String badgeName) async {
    final user = currentAuthUser;
    if (user == null) return false;
    try {
      final badge = await _client
          .from('badges')
          .select('id')
          .eq('nama', badgeName)
          .maybeSingle();
      if (badge == null) return false;
      final inserted = await _client
          .from('user_badges')
          .upsert({
            'user_id': user.id,
            'badge_id': (badge as Map)['id'].toString(),
          }, onConflict: 'user_id,badge_id', ignoreDuplicates: true)
          .select();
      // Baris yang bentrok (sudah punya) tidak dikembalikan — jadi
      // hasil kosong artinya lencana sudah pernah didapat.
      return (inserted as List).isNotEmpty;
    } catch (e) {
      debugPrint('awardBadge $badgeName gagal: $e');
      return false;
    }
  }

  /// Beri semua lencana yang syaratnya sudah terpenuhi tapi belum
  /// tercatat di user_badges (misalnya modul sudah 100% sebelum
  /// perbaikan ini, atau kuis selesai sebelum lencananya ditulis).
  /// Sekali saja per lencana — awardBadge sudah memeriksa dulu.
  /// Mengembalikan nama lencana yang BARU didapat.
  Future<List<String>> syncEarnedBadges() async {
    final user = currentAuthUser;
    if (user == null) return [];
    final newly = <String>[];
    try {
      final results = await getQuizResults();
      if (results.isNotEmpty) {
        if (await awardBadge('Kuis Pertama')) newly.add('Kuis Pertama');
        if (results.any((r) => r.totalSoal > 0 && r.skor >= r.totalSoal)) {
          if (await awardBadge('Kuis Sempurna')) newly.add('Kuis Sempurna');
        }
      }
      final progress = await getUserProgress();
      final finishedLessons = progress.entries
          .where((e) => e.value['selesai'] == true)
          .map((e) => e.key)
          .toList();
      if (finishedLessons.isNotEmpty) {
        if (await awardBadge('Modul Pertama Selesai')) {
          newly.add('Modul Pertama Selesai');
        }
        // 'Langkah Perdana' (daftar + selesaikan pelajaran pertama):
        // sebelumnya hanya diberikan lewat tombol manual "Tandai
        // Selesai" di detail pelajaran, jadi pengguna yang menyelesaikan
        // modul lewat kuis tidak pernah mendapatkannya.
        if (await awardBadge('Langkah Perdana')) {
          newly.add('Langkah Perdana');
        }
        // Lencana per modul yang sudah selesai.
        try {
          final lessons = await getLessons();
          final kategoriById = <String, String>{
            for (final l in lessons) l.id.toString(): l.kategori,
          };
          const badgeByKategori = {
            'Abjad': 'Pelajar Abjad',
            'Angka': 'Pelajar Angka',
            'Percakapan': 'Penyapa Ramah',
            'Sapaan': 'Penyapa Ramah',
          };
          final seenKategori = <String>{};
          for (final id in finishedLessons) {
            final badge = badgeByKategori[kategoriById[id]];
            if (badge != null && seenKategori.add(badge)) {
              if (await awardBadge(badge)) newly.add(badge);
            }
          }
        } catch (_) {}
      }
      // Lencana streak (dari angka streak yang tersimpan di profil).
      try {
        final profile = await getProfile();
        final streak = int.tryParse(profile?['streak']?.toString() ?? '0') ?? 0;
        if (streak >= 30) {
          if (await awardBadge('Streak 30 Hari')) newly.add('Streak 30 Hari');
        }
        if (streak >= 14) {
          if (await awardBadge('Streak 14 Hari')) newly.add('Streak 14 Hari');
        }
        if (streak >= 7) {
          if (await awardBadge('Streak 7 Hari')) newly.add('Streak 7 Hari');
        }
      } catch (_) {}
      // 'Bookmark Pertama': pengguna yang sudah punya bookmark di tabel
      // bookmarks ikut mendapat lencana ini (backfill). Sebelumnya tidak
      // ada jalur yang memeriksa bookmark sama sekali.
      try {
        final bookmarked = await getBookmarkedSignIds();
        if (bookmarked.isNotEmpty) {
          if (await awardBadge('Bookmark Pertama')) {
            newly.add('Bookmark Pertama');
          }
        }
      } catch (_) {}
    } catch (_) {}
    return newly;
  }

  // --- 8. Notifikasi (/notifications) ---

  /// Template notifikasi dari database (hanya yang aktif).
  /// Isinya 4 template "pertama kali" — tidak ada "Modul Bab 4 Tersedia".
  /// Baris duplikat per judul dibuang (yang pertama menang): file SQL
  /// demo pernah dijalankan dua kali sebelum ada batas unik di judul,
  /// jadi tabel bisa berisi template yang sama lebih dari sekali.
  Future<List<Map<String, dynamic>>> getNotifications() async {
    try {
      final data = await _client
          .from('notifications')
          .select('*')
          .eq('aktif', true)
          .order('created_at', ascending: true);
      final seenTitles = <String>{};
      final unique = <Map<String, dynamic>>[];
      for (final item in (data as List)) {
        final row = Map<String, dynamic>.from(item as Map);
        final title = (row['judul']?.toString() ?? '').trim();
        if (title.isEmpty || !seenTitles.add(title)) continue;
        unique.add(row);
      }
      return unique;
    } catch (_) {
      return [];
    }
  }

  // --- 9. Progres belajar (/user_progress) ---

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

  // --- 10. Riwayat Penerjemah (/translation_history) ---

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

  // --- 11. Bookmark Kamus (/bookmarks) ---

  Future<void> saveBookmark(String signId) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      await _client.from('bookmarks').upsert({
        'user_id': user.id,
        'sign_id': signId,
      }, onConflict: 'user_id,sign_id');
    } catch (_) {}
  }

  Future<void> deleteBookmark(String signId) async {
    final user = currentAuthUser;
    if (user == null) return;
    try {
      await _client
          .from('bookmarks')
          .delete()
          .eq('user_id', user.id)
          .eq('sign_id', signId);
    } catch (_) {}
  }

  Future<Set<String>> getBookmarkedSignIds() async {
    final user = currentAuthUser;
    if (user == null) return {};
    try {
      final data = await _client
          .from('bookmarks')
          .select('sign_id')
          .eq('user_id', user.id);
      return (data as List)
          .map((item) => (item as Map)['sign_id'].toString())
          .toSet();
    } catch (_) {
      return {};
    }
  }
}
