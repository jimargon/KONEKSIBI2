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
}
