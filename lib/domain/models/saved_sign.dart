import 'sign.dart';

/// Model domain untuk Kosakata Kamus Tersimpan (Saved Sign)
class SavedSign {
  final int? id;
  final String userId;
  final String signId;
  final String? catatan;
  final DateTime savedAt;
  final Sign? sign;

  const SavedSign({
    this.id,
    required this.userId,
    required this.signId,
    this.catatan,
    required this.savedAt,
    this.sign,
  });

  SavedSign copyWith({
    int? id,
    String? userId,
    String? signId,
    String? catatan,
    DateTime? savedAt,
    Sign? sign,
  }) {
    return SavedSign(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      signId: signId ?? this.signId,
      catatan: catatan ?? this.catatan,
      savedAt: savedAt ?? this.savedAt,
      sign: sign ?? this.sign,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'sign_id': signId,
      'catatan': catatan,
      'saved_at': savedAt.toIso8601String(),
    };
  }

  factory SavedSign.fromMap(Map<String, dynamic> map, [Sign? sign]) {
    return SavedSign(
      id: map['id'] as int?,
      userId: map['user_id'] as String? ?? 'guest',
      signId: map['sign_id'] as String,
      catatan: map['catatan'] as String?,
      savedAt: DateTime.tryParse(map['saved_at'] as String? ?? '') ?? DateTime.now(),
      sign: sign,
    );
  }
}
