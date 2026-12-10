/// Model Domain Progress Belajar Pengguna (PRD Isyarat Bagian 10)
/// REDESAIN (10 Des 2026): tanpa streak — hanya progres belajar
/// (pelajaran selesai + rata-rata skor).
class UserProgress {
  final int pelajaranSelesai;
  final double rataRataSkor;

  const UserProgress({
    required this.pelajaranSelesai,
    required this.rataRataSkor,
  });

  static const UserProgress initial = UserProgress(
    pelajaranSelesai: 0,
    rataRataSkor: 0.0,
  );

  UserProgress copyWith({
    int? pelajaranSelesai,
    double? rataRataSkor,
  }) {
    return UserProgress(
      pelajaranSelesai: pelajaranSelesai ?? this.pelajaranSelesai,
      rataRataSkor: rataRataSkor ?? this.rataRataSkor,
    );
  }
}

