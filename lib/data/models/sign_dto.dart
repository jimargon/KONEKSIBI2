import '../../domain/models/sign.dart';

class SignDto {
  final String id;
  final String label;
  final String gambarUrl;
  final String deskripsiGerakan;
  final String? kategori;
  final String? dialek;

  const SignDto({
    required this.id,
    required this.label,
    required this.gambarUrl,
    required this.deskripsiGerakan,
    this.kategori,
    this.dialek,
  });

  factory SignDto.fromJson(Map<String, dynamic> json) {
    return SignDto(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      gambarUrl: json['gambarUrl']?.toString() ?? '',
      deskripsiGerakan: json['deskripsiGerakan']?.toString() ?? '',
      kategori: json['kategori']?.toString(),
      dialek: json['dialek']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'label': label,
      'gambarUrl': gambarUrl,
      'deskripsiGerakan': deskripsiGerakan,
      if (kategori != null) 'kategori': kategori,
      if (dialek != null) 'dialek': dialek,
    };
  }

  Sign toDomain() {
    return Sign(
      id: id,
      label: label,
      gambarUrl: gambarUrl,
      deskripsiGerakan: deskripsiGerakan,
      kategori: kategori,
      dialek: dialek,
    );
  }

  factory SignDto.fromDomain(Sign sign) {
    return SignDto(
      id: sign.id,
      label: sign.label,
      gambarUrl: sign.gambarUrl,
      deskripsiGerakan: sign.deskripsiGerakan,
      kategori: sign.kategori,
      dialek: sign.dialek,
    );
  }
}

