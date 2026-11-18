import '../../domain/models/quiz_result.dart';

class QuizResultDto {
  final String id;
  final String lessonId;
  final int skor;
  final int totalSoal;
  final String waktu;

  const QuizResultDto({
    required this.id,
    required this.lessonId,
    required this.skor,
    required this.totalSoal,
    required this.waktu,
  });

  factory QuizResultDto.fromJson(Map<String, dynamic> json) {
    return QuizResultDto(
      id: json['id']?.toString() ?? '',
      lessonId: json['lessonId']?.toString() ?? '',
      skor: int.tryParse(json['skor']?.toString() ?? '0') ?? 0,
      totalSoal: int.tryParse(json['totalSoal']?.toString() ?? '0') ?? 0,
      waktu: json['waktu']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'lessonId': lessonId,
      'skor': skor,
      'totalSoal': totalSoal,
      'waktu': waktu,
    };
  }

  QuizResult toDomain() {
    return QuizResult(
      id: id,
      lessonId: lessonId,
      skor: skor,
      totalSoal: totalSoal,
      waktu: DateTime.tryParse(waktu) ?? DateTime.now(),
    );
  }

  factory QuizResultDto.fromDomain(QuizResult result) {
    return QuizResultDto(
      id: result.id,
      lessonId: result.lessonId,
      skor: result.skor,
      totalSoal: result.totalSoal,
      waktu: result.waktu.toIso8601String(),
    );
  }
}

