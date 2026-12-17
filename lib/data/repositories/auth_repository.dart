import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent;

import '../../domain/models/user.dart';
import '../services/api_client.dart';
import '../services/local_storage_service.dart';
import '../services/supabase_service.dart';
import 'user_repository.dart';

/// Repository untuk autentikasi dan manajemen sesi pengguna.
/// Berperan sebagai Single Source of Truth bagi ViewModel.
class AuthRepository {
  final SupabaseService? supabaseService;
  final ApiClient apiClient;
  final LocalStorageService storage;
  final UserRepository? userRepository;

  AuthRepository({
    this.supabaseService,
    required this.apiClient,
    required this.storage,
    this.userRepository,
  });

  /// Status apakah onboarding sudah pernah diselesaikan
  bool get hasSeenOnboarding => storage.hasSeenOnboarding;

  /// Tandai onboarding selesai
  Future<void> setOnboardingCompleted() async {
    await storage.setOnboardingCompleted();
  }

  /// Cek apakah pengguna sedang login aktif
  bool get isLoggedIn {
    if (supabaseService != null) {
      return supabaseService!.isAuthenticated || storage.isLoggedIn;
    }
    return storage.isLoggedIn;
  }

  /// Ambil data pengguna yang sedang login saat ini
  User? get currentUser {
    final dto = storage.getUser();
    return dto?.toDomain();
  }

  /// Masuk dengan email dan password
  Future<User> signIn({
    required String email,
    required String password,
  }) async {
    if (supabaseService != null) {
      final userDto = await supabaseService!.signIn(
        email: email,
        password: password,
      );
      final user = userDto.toDomain();
      try {
        await userRepository?.saveUser(user);
      } catch (_) {}
      return user;
    } else {
      // Fallback API client
      final userDto = await apiClient.loginUser(email: email, password: password);
      await storage.saveUser(userDto);
      final user = userDto.toDomain();
      try {
        await userRepository?.saveUser(user);
      } catch (_) {}
      return user;
    }
  }

  /// Registrasi akun baru
  Future<User> signUp({
    required String nama,
    required String email,
    required String password,
  }) async {
    if (supabaseService != null) {
      final userDto = await supabaseService!.signUp(
        nama: nama,
        email: email,
        password: password,
      );
      final user = userDto.toDomain();
      try {
        await userRepository?.saveUser(user);
      } catch (_) {}
      return user;
    } else {
      // Fallback API client
      final userDto = await apiClient.registerUser(
        nama: nama,
        email: email,
        password: password,
      );
      await storage.saveUser(userDto);
      final user = userDto.toDomain();
      try {
        await userRepository?.saveUser(user);
      } catch (_) {}
      return user;
    }
  }

  /// Keluar dari sesi aplikasi
  Future<void> signOut() async {
    if (supabaseService != null) {
      await supabaseService!.signOut();
    } else {
      await storage.clearSession();
    }
  }

  /// Apakah reset kata sandi lewat email tersedia (Supabase
  /// terkonfigurasi). Tanpa Supabase tidak ada layanan email,
  /// jadi fitur ini tidak bisa jalan.
  bool get isPasswordResetAvailable => supabaseService != null;

  /// Aliran peristiwa "pengguna membuka tautan reset kata sandi
  /// dari email" (passwordRecovery dari Supabase Auth). Gerbang
  /// aplikasi mendengarkan ini untuk menampilkan formulir kata
  /// sandi baru, karena sesi pemulihan membuat pengguna terlihat
  /// sudah masuk padahal kata sandinya belum diganti.
  Stream<void> get onPasswordRecovery {
    final service = supabaseService;
    if (service == null) return const Stream.empty();
    return service.onAuthStateChange
        .where((state) => state.event == AuthChangeEvent.passwordRecovery)
        .map((_) {});
  }

  /// Kirim tautan reset kata sandi ke email pengguna.
  Future<void> sendPasswordResetEmail({required String email}) async {
    final service = supabaseService;
    if (service == null) {
      throw Exception('Reset kata sandi belum tersedia.');
    }
    await service.sendPasswordResetEmail(email: email);
  }

  /// Simpan kata sandi baru dari sesi pemulihan tautan email,
  /// lalu pengguna dianggap masuk seperti biasa.
  Future<User> updatePasswordAfterRecovery({
    required String newPassword,
  }) async {
    final service = supabaseService;
    if (service == null) {
      throw Exception('Reset kata sandi belum tersedia.');
    }
    final userDto = await service.updatePasswordAfterRecovery(
      newPassword: newPassword,
    );
    final user = userDto.toDomain();
    try {
      await userRepository?.saveUser(user);
    } catch (_) {}
    return user;
  }
}
