import '../../domain/models/lesson.dart';
import 'sign_dto.dart';

class LessonDto {
  final String id;
  final String kategori;
  final String judul;
  final List<SignDto> signs;
  final int urutan;
  final bool? isCompleted;

  const LessonDto({
    required this.id,
    required this.kategori,
    required this.judul,
    required this.signs,
    required this.urutan,
    this.isCompleted,
  });

  factory LessonDto.fromJson(Map<String, dynamic> json) {
    var rawSigns = json['signs'];
    List<SignDto> parsedSigns = [];
    if (rawSigns is List) {
      parsedSigns = rawSigns
          .whereType<Map<String, dynamic>>()
          .map((s) => SignDto.fromJson(s))
          .toList();
    }

    return LessonDto(
      id: json['id']?.toString() ?? '',
      kategori: json['kategori']?.toString() ?? 'Umum',
      judul: json['judul']?.toString() ?? '',
      signs: parsedSigns,
      urutan: int.tryParse(json['urutan']?.toString() ?? '0') ?? 0,
      isCompleted: json['isCompleted'] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'kategori': kategori,
      'judul': judul,
      'signs': signs.map((s) => s.toJson()).toList(),
      'urutan': urutan,
      if (isCompleted != null) 'isCompleted': isCompleted,
    };
  }

  Lesson toDomain() {
    return Lesson(
      id: id,
      kategori: kategori,
      judul: judul,
      signs: signs.map((s) => s.toDomain()).toList(),
      urutan: urutan,
      isCompleted: isCompleted ?? false,
    );
  }

  factory LessonDto.fromDomain(Lesson lesson) {
    return LessonDto(
      id: lesson.id,
      kategori: lesson.kategori,
      judul: lesson.judul,
      signs: lesson.signs.map((s) => SignDto.fromDomain(s)).toList(),
      urutan: lesson.urutan,
      isCompleted: lesson.isCompleted,
    );
  }
}

