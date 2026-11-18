/// Model Domain Sign / Isyarat (PRD Isyarat Bagian 10)
/// Entri gestur bahasa isyarat BISINDO
class Sign {
  final String id;
  final String label;
  final String gambarUrl;
  final String deskripsiGerakan;
  final String? kategori;

  const Sign({
    required this.id,
    required this.label,
    required this.gambarUrl,
    required this.deskripsiGerakan,
    this.kategori,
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

