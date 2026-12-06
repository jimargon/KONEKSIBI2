import 'package:flutter/foundation.dart';

/// Sinyal ringan bahwa data progres pengguna berubah (XP/level/streak,
/// persen modul, lencana). Layar Beranda, Belajar, dan Profil hidup di
/// IndexedStack sehingga state-nya tidak dibuat ulang saat pindah tab —
/// tanpa sinyal ini, angka di layar tetap angka lama dari saat aplikasi
/// dibuka, walau database sudah berubah. Setiap layar yang menampilkan
/// progres mendengarkan sinyal ini dan memuat ulang dari Supabase.
class ProfileSync {
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static void notifyChanged() {
    version.value++;
  }

  /// Sinyal ringan khusus waktu belajar. Dipakai StudySessionTracker setiap
  /// kali detik belajar berhasil dicatat. Beranda dan Profil mendengarkan
  /// sinyal ini untuk memuat ulang menit hari ini SAJA — tanpa memuat ulang
  /// seluruh pelajaran (fetchLessons penuh membuat tab Belajar berkedip
  /// dengan spinner loading).
  static final ValueNotifier<int> studyTimeVersion = ValueNotifier<int>(0);

  static void notifyStudyTimeChanged() {
    studyTimeVersion.value++;
  }
}
