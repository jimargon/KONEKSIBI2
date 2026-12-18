import '../../domain/models/sign.dart';

/// DTO isyarat.
///
/// Supabase mengembalikan kunci snake_case (gambar_url,
/// deskripsi_gerakan, langkah_panduan), sedangkan MockAPI dan cache
/// lokal memakai camelCase (gambarUrl, deskripsiGerakan). fromJson
/// menerima keduanya: sebelumnya hanya camelCase yang dibaca, sehingga
/// setiap isyarat dari Supabase sampai ke aplikasi dengan gambar dan
/// deskripsi kosong, lalu layar detail menampilkan langkah cadangan
/// yang sama untuk semua isyarat.
class SignDto {
  final String id;
  final String label;
  final String gambarUrl;
  final String deskripsiGerakan;
  final String? kategori;
  final String? dialek;
  final String? arahGerak;
  final List<SignStep>? langkahPanduan;
  final String? perhatianKhusus;
  final String? tipeTangan;
  final String? tipeGerakan;
  final String? levelKesulitan;
  final String? videoUrl;
  final String? contohKalimat;

  const SignDto({
    required this.id,
    required this.label,
    required this.gambarUrl,
    required this.deskripsiGerakan,
    this.kategori,
    this.dialek,
    this.arahGerak,
    this.langkahPanduan,
    this.perhatianKhusus,
    this.tipeTangan,
    this.tipeGerakan,
    this.levelKesulitan,
    this.videoUrl,
    this.contohKalimat,
  });

  static String _pickString(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    return '';
  }

  static String? _pickNullableString(
      Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    return null;
  }

  static List<SignStep>? _parseSteps(dynamic raw) {
    if (raw is! List) return null;
    final steps = <SignStep>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final number = int.tryParse(item['stepNumber']?.toString() ?? '') ??
          int.tryParse(item['step_number']?.toString() ?? '') ??
          (steps.length + 1);
      final title = item['title']?.toString() ?? '';
      final description = item['description']?.toString() ?? '';
      if (title.isEmpty && description.isEmpty) continue;
      steps.add(SignStep(
        stepNumber: number,
        title: title,
        description: description,
      ));
    }
    return steps.isEmpty ? null : steps;
  }

  factory SignDto.fromJson(Map<String, dynamic> json) {
    return SignDto(
      id: (json['id_isyarat'] ?? json['id'])?.toString() ?? '',
      label: (json['nama'] ?? json['label'])?.toString() ?? '',
      gambarUrl: _pickString(json, ['gambarUrl', 'gambar_url']),
      deskripsiGerakan:
          _pickString(json, ['deskripsiGerakan', 'deskripsi_gerakan']),
      kategori: _pickNullableString(json, ['kategori']),
      dialek: _pickNullableString(json, ['dialek']),
      arahGerak: _pickNullableString(json, ['arahGerak', 'arah_gerak']),
      langkahPanduan:
          _parseSteps(json['langkahPanduan'] ?? json['langkah_panduan']),
      perhatianKhusus:
          _pickNullableString(json, ['perhatianKhusus', 'perhatian_khusus']),
      tipeTangan: _pickNullableString(json, ['tipeTangan', 'tipe_tangan']),
      tipeGerakan: _pickNullableString(json, ['tipeGerakan', 'tipe_gerakan']),
      levelKesulitan:
          _pickNullableString(json, ['levelKesulitan', 'level_kesulitan']),
      videoUrl: _pickNullableString(json, ['videoUrl', 'video_url']),
      contohKalimat:
          _pickNullableString(json, ['contohKalimat', 'contoh_kalimat']),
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
      if (arahGerak != null) 'arahGerak': arahGerak,
      if (langkahPanduan != null)
        'langkahPanduan': langkahPanduan!
            .map((s) => {
                  'stepNumber': s.stepNumber,
                  'title': s.title,
                  'description': s.description,
                })
            .toList(),
      if (perhatianKhusus != null) 'perhatianKhusus': perhatianKhusus,
      if (tipeTangan != null) 'tipeTangan': tipeTangan,
      if (tipeGerakan != null) 'tipeGerakan': tipeGerakan,
      if (levelKesulitan != null) 'levelKesulitan': levelKesulitan,
      if (videoUrl != null) 'videoUrl': videoUrl,
      if (contohKalimat != null) 'contohKalimat': contohKalimat,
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
      arahGerak: arahGerak,
      langkahPanduan: langkahPanduan,
      perhatianKhusus: perhatianKhusus,
      tipeTangan: tipeTangan,
      tipeGerakan: tipeGerakan,
      levelKesulitan: levelKesulitan,
      videoUrl: videoUrl,
      contohKalimat: contohKalimat,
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
      arahGerak: sign.arahGerak,
      langkahPanduan: sign.langkahPanduan,
      perhatianKhusus: sign.perhatianKhusus,
      tipeTangan: sign.tipeTangan,
      tipeGerakan: sign.tipeGerakan,
      levelKesulitan: sign.levelKesulitan,
      videoUrl: sign.videoUrl,
      contohKalimat: sign.contohKalimat,
    );
  }
}
