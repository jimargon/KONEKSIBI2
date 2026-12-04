/// Langkah panduan gerak spesifik per isyarat
class SignStep {
  final int stepNumber;
  final String title;
  final String description;

  const SignStep({
    required this.stepNumber,
    required this.title,
    required this.description,
  });
}

/// Model Domain Sign / Isyarat (PRD Isyarat Bagian 10)
/// Entri gestur bahasa isyarat BISINDO
class Sign {
  final String id;
  final String label;
  final String gambarUrl;
  final String deskripsiGerakan;
  final String? kategori;
  final String? arahGerak;
  final List<SignStep>? langkahPanduan;
  final String? perhatianKhusus;
  final String? tipeTangan;
  final String? tipeGerakan;
  final String? levelKesulitan;
  final String? dialek;
  final String? videoUrl;
  final String? contohKalimat;

  const Sign({
    required this.id,
    required this.label,
    required this.gambarUrl,
    required this.deskripsiGerakan,
    this.kategori,
    this.arahGerak,
    this.langkahPanduan,
    this.perhatianKhusus,
    this.tipeTangan,
    this.tipeGerakan,
    this.levelKesulitan,
    this.dialek,
    this.videoUrl,
    this.contohKalimat,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Sign &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          label == other.label;

  @override
  int get hashCode => id.hashCode ^ label.hashCode;
}

