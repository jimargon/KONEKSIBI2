/// Model Domain User (PRD Isyarat Bagian 10)
/// Model bersifat immutable dengan semua field final.
class User {
  final String id;
  final String nama;
  final String email;
  final String passwordHash;
  final DateTime dibuatPada;

  const User({
    required this.id,
    required this.nama,
    required this.email,
    required this.passwordHash,
    required this.dibuatPada,
  });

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

