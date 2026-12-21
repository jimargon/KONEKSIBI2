/// Satu baris riwayat kuis (tabel riwayat_kuis, 21 Desember 2026).
class QuizHistory {
  final String id;
  final String jenisKuis; // Abjad / Angka / Sapaan / Harian
  final int skorBenar;
  final int totalSoal;
  final DateTime dibuatPada;

  const QuizHistory({
    required this.id,
    required this.jenisKuis,
    required this.skorBenar,
    required this.totalSoal,
    required this.dibuatPada,
  });

  factory QuizHistory.fromRow(Map<String, dynamic> row) => QuizHistory(
        id: row['id_riwayat']?.toString() ?? '',
        jenisKuis: row['jenis_kuis']?.toString() ?? 'Harian',
        skorBenar: (row['skor_benar'] as num?)?.toInt() ?? 0,
        totalSoal: (row['total_soal'] as num?)?.toInt() ?? 0,
        dibuatPada:
            DateTime.tryParse(row['dibuat_pada']?.toString() ?? '') ??
                DateTime.now(),
      );

  String get waktuText {
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final d = dibuatPada.toLocal();
    final jam = d.hour.toString().padLeft(2, '0');
    final menit = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${bulan[d.month - 1]} ${d.year}, $jam.$menit';
  }
}
