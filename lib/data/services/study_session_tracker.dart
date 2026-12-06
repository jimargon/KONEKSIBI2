import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:isyarat/data/repositories/user_repository.dart';
import 'package:isyarat/data/services/local_storage_service.dart';
import 'package:isyarat/data/services/profile_sync.dart';
import 'package:isyarat/data/services/supabase_service.dart';

/// Menghitung waktu belajar SELAMA aplikasi dipakai, bukan cuma saat kuis
/// selesai.
///
/// Masalah sebelumnya: detik belajar hanya dicatat di akhir kuis
/// (`_saveQuizInBackground` memanggil `recordStudyTime` dengan durasi kuis).
/// Kalau pengguna 5-8 menit membuka pelajaran, Kamus, atau Penerjemah tanpa
/// kuis, "Waktu Belajar" di Profil dan "Target Harian" di Beranda diam di
/// angka yang sama.
///
/// Cara kerja: begitu pengguna masuk, tracker mulai menghitung dari waktu
/// berjalan. Setiap 30 detik detik yang terkumpul dicatat lewat
/// `UserRepository.recordStudyTime` (di Web tidak ada SQLite, jadi jalurnya
/// jatuh ke penyimpanan in-memory di UserRepository — tetap tercatat), lalu
/// `ProfileSync.notifyStudyTimeChanged()` supaya Beranda dan Profil memuat
/// ulang menit hari ini TANPA memuat ulang seluruh halaman. Waktu juga
/// dicatat saat aplikasi pindah ke latar belakang / ditutup, dan saat kuis
/// selesai (`_finishQuiz` memanggil `flush()`).
class StudySessionTracker with WidgetsBindingObserver {
  final UserRepository userRepository;
  final SupabaseService? supabaseService;
  final LocalStorageService storage;

  Timer? _timer;
  DateTime? _lastFlush;
  bool _running = false;

  static const _flushInterval = Duration(seconds: 30);

  StudySessionTracker({
    required this.userRepository,
    required this.supabaseService,
    required this.storage,
  });

  void start() {
    if (_running) return;
    _running = true;
    _lastFlush = DateTime.now();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_flushInterval, (_) => _flush(minSeconds: 5));
  }

  void stop() {
    // Catat dulu detik terakhir SEBELUM menandai tracker berhenti
    // (flush menolak jalan kalau _running sudah false).
    final pending = flush();
    _running = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(pending);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_running) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      // Aplikasi ditutup / pindah ke latar: catat dulu detik yang sudah
      // berjalan supaya tidak hilang.
      unawaited(flush());
    } else if (state == AppLifecycleState.resumed) {
      // Waktu di latar belakang tidak dihitung sebagai waktu belajar.
      _lastFlush = DateTime.now();
    }
  }

  /// Menyimpan detik yang sudah berjalan sejak flush terakhir.
  /// Mengembalikan true kalau detik berhasil dicatat (atau memang tidak ada
  /// yang perlu dicatat); false kalau tracker belum jalan, belum ada
  /// pengguna yang masuk, atau penyimpanan gagal — pemanggil boleh mencoba
  /// lagi nanti, tidak ada detik yang hilang dari penanda waktu.
  Future<bool> flush() => _flush(minSeconds: 1);

  Future<bool> _flush({required int minSeconds}) async {
    if (!_running) return false;
    final last = _lastFlush;
    if (last == null) return false;
    final seconds = DateTime.now().difference(last).inSeconds;
    if (seconds < minSeconds) return true;
    final userId = _currentUserId();
    if (userId == null) return false;
    try {
      await userRepository.recordStudyTime(
        userId: userId,
        durationSeconds: seconds,
      );
    } catch (_) {
      // Penanda waktu TIDAK dimajukan: detik yang sama dicoba lagi di
      // flush berikutnya.
      return false;
    }
    _lastFlush = DateTime.now();
    ProfileSync.notifyStudyTimeChanged();
    return true;
  }

  String? _currentUserId() {
    final authUser = supabaseService?.currentAuthUser;
    if (authUser != null) return authUser.id;
    return storage.getUser()?.id;
  }
}
