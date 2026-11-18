import '../../domain/models/user.dart';

class UserDto {
  final String id;
  final String nama;
  final String email;
  final String passwordHash;
  final String dibuatPada;

  const UserDto({
    required this.id,
    required this.nama,
    required this.email,
    required this.passwordHash,
    required this.dibuatPada,
  });

  factory UserDto.fromJson(Map<String, dynamic> json) {
    return UserDto(
      id: json['id']?.toString() ?? '',
      nama: json['nama']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      passwordHash: json['passwordHash']?.toString() ?? '',
      dibuatPada: json['dibuatPada']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'nama': nama,
      'email': email,
      'passwordHash': passwordHash,
      'dibuatPada': dibuatPada,
    };
  }

  User toDomain() {
    return User(
      id: id,
      nama: nama,
      email: email,
      passwordHash: passwordHash,
      dibuatPada: DateTime.tryParse(dibuatPada) ?? DateTime.now(),
    );
  }

  factory UserDto.fromDomain(User user) {
    return UserDto(
      id: user.id,
      nama: user.nama,
      email: user.email,
      passwordHash: user.passwordHash,
      dibuatPada: user.dibuatPada.toIso8601String(),
    );
  }
}

