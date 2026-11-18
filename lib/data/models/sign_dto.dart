import '../../domain/models/sign.dart';

class SignDto {
  final String id;
  final String label;
  final String gambarUrl;
  final String deskripsiGerakan;
  final String? kategori;

  const SignDto({
    required this.id,
    required this.label,
    required this.gambarUrl,
    required this.deskripsiGerakan,
    this.kategori,
  });

  factory SignDto.fromJson(Map<String, dynamic> json) {
    return SignDto(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      gambarUrl: json['gambarUrl']?.toString() ?? '',
      deskripsiGerakan: json['deskripsiGerakan']?.toString() ?? '',
      kategori: json['kategori']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'label': label,
      'gambarUrl': gambarUrl,
      'deskripsiGerakan': deskripsiGerakan,
      if (kategori != null) 'kategori': kategori,
    };
  }

  Sign toDomain() {
    return Sign(
      id: id,
      label: label,
      gambarUrl: gambarUrl,
      deskripsiGerakan: deskripsiGerakan,
      kategori: kategori,
    );
  }

  factory SignDto.fromDomain(Sign sign) {
    return SignDto(
      id: sign.id,
      label: sign.label,
      gambarUrl: sign.gambarUrl,
      deskripsiGerakan: sign.deskripsiGerakan,
      kategori: sign.kategori,
    );
  }
}

