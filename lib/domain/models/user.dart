/// Model Domain User (PRD Isyarat Bagian 10)
/// Model bersifat immutable dengan semua field final.
class User {
  final String id;
  final String nama;
  final String email;
  final String passwordHash;
  final DateTime dibuatPada;
  final String? avatarUrl;

  const User({
    required this.id,
    required this.nama,
    required this.email,
    required this.passwordHash,
    required this.dibuatPada,
    this.avatarUrl,
  });

  /// Salinan dengan nama/foto baru (mis. setelah profil diubah).
  User copyWith({String? nama, String? avatarUrl}) {
    return User(
      id: id,
      nama: nama ?? this.nama,
      email: email,
      passwordHash: passwordHash,
      dibuatPada: dibuatPada,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is User &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          email == other.email;

  @override
  int get hashCode => id.hashCode ^ email.hashCode;
}

