import 'sign.dart';

/// Model Domain Lesson / Pelajaran (PRD Isyarat Bagian 10)
class Lesson {
  final String id;
  final String kategori;
  final String judul;
  final List<Sign> signs;
  final int urutan;
  final bool isCompleted;
  final String? deskripsi;

  const Lesson({
    required this.id,
    required this.kategori,
    required this.judul,
    required this.signs,
    required this.urutan,
    this.isCompleted = false,
    this.deskripsi,
  });

  Lesson copyWith({
    String? id,
    String? kategori,
    String? judul,
    List<Sign>? signs,
    int? urutan,
    bool? isCompleted,
    String? deskripsi,
  }) {
    return Lesson(
      id: id ?? this.id,
      kategori: kategori ?? this.kategori,
      judul: judul ?? this.judul,
      signs: signs ?? this.signs,
      urutan: urutan ?? this.urutan,
      isCompleted: isCompleted ?? this.isCompleted,
      deskripsi: deskripsi ?? this.deskripsi,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Lesson && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

