/// Model Domain Progress Belajar Pengguna (PRD Isyarat Bagian 10)
class UserProgress {
  final int pelajaranSelesai;
  final double rataRataSkor;
  final int streakHari;

  const UserProgress({
    required this.pelajaranSelesai,
    required this.rataRataSkor,
    required this.streakHari,
  });

  static const UserProgress initial = UserProgress(
    pelajaranSelesai: 0,
    rataRataSkor: 0.0,
    streakHari: 0,
  );

  UserProgress copyWith({
    int? pelajaranSelesai,
    double? rataRataSkor,
    int? streakHari,
  }) {
    return UserProgress(
      pelajaranSelesai: pelajaranSelesai ?? this.pelajaranSelesai,
      rataRataSkor: rataRataSkor ?? this.rataRataSkor,
      streakHari: streakHari ?? this.streakHari,
    );
  }
}

