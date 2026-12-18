import 'package:flutter/material.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../domain/models/user.dart';

enum AuthTab { login, register }

class AuthViewModel extends ChangeNotifier {
  final AuthRepository authRepository;

  AuthViewModel({required this.authRepository});

  AuthTab _currentTab = AuthTab.login;
  AuthTab get currentTab => _currentTab;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _obscurePassword = true;
  bool get obscurePassword => _obscurePassword;

  bool _obscureConfirmPassword = true;
  bool get obscureConfirmPassword => _obscureConfirmPassword;

  User? _currentUser;
  User? get currentUser => _currentUser ?? authRepository.currentUser;

  /// Perbarui pengguna yang sedang login setelah profil diubah
  /// (nama/foto), supaya layar yang mendengarkan AuthViewModel —
  /// mis. sapaan "Halo, ..." dan avatar di Beranda — langsung
  /// menampilkan data baru tanpa reload. Sebelumnya, Beranda terus
  /// memakai data dari saat login, karena _currentUser ini tidak
  /// pernah diperbarui setelah login; di situlah rantai pembaruan
  /// dari halaman Ubah Profil ke Beranda putus.
  void updateCurrentUser({
    String? nama,
    String? avatarUrl,
    bool hapusFoto = false,
  }) {
    final base = _currentUser ?? authRepository.currentUser;
    if (base == null) return;
    _currentUser = base.copyWith(
      nama: nama ?? base.nama,
      avatarUrl: avatarUrl ?? base.avatarUrl,
      hapusFoto: hapusFoto,
    );
    notifyListeners();
  }

  void setTab(AuthTab tab) {
    if (_currentTab != tab) {
      _currentTab = tab;
      _errorMessage = null;
      notifyListeners();
    }
  }

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  void toggleConfirmPasswordVisibility() {
    _obscureConfirmPassword = !_obscureConfirmPassword;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      _errorMessage = 'Alamat email wajib diisi.';
      notifyListeners();
      return false;
    }
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanEmail)) {
      _errorMessage = 'Format alamat email tidak valid.';
      notifyListeners();
      return false;
    }
    if (password.isEmpty) {
      _errorMessage = 'Kata sandi wajib diisi.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await authRepository.signIn(
        email: cleanEmail,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = _parseErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String nama,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final cleanNama = nama.trim();
    final cleanEmail = email.trim();

    if (cleanNama.isEmpty) {
      _errorMessage = 'Nama lengkap wajib diisi.';
      notifyListeners();
      return false;
    }
    if (cleanEmail.isEmpty) {
      _errorMessage = 'Alamat email wajib diisi.';
      notifyListeners();
      return false;
    }
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanEmail)) {
      _errorMessage = 'Format alamat email tidak valid.';
      notifyListeners();
      return false;
    }
    if (password.length < 8) {
      _errorMessage = 'Kata sandi minimal 8 karakter.';
      notifyListeners();
      return false;
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password)) {
      _errorMessage = 'Kata sandi harus ada huruf dan angka.';
      notifyListeners();
      return false;
    }
    if (password != confirmPassword) {
      _errorMessage = 'Konfirmasi kata sandi tidak cocok.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await authRepository.signUp(
        nama: cleanNama,
        email: cleanEmail,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = _parseErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  /// Minta tautan reset kata sandi dikirim ke email (17 Desember
  /// 2026). Mengembalikan null kalau permintaan terkirim, atau
  /// pesan kesalahan berbahasa Indonesia sederhana. Pesan sukses
  /// ditampilkan pemanggil dan sengaja tidak memastikan email itu
  /// terdaftar atau tidak, supaya keberadaan akun tidak bocor.
  Future<String?> requestPasswordReset({required String email}) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      return 'Alamat email wajib diisi.';
    }
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(cleanEmail)) {
      return 'Format alamat email tidak valid.';
    }
    if (!authRepository.isPasswordResetAvailable) {
      return 'Reset kata sandi belum tersedia saat ini.';
    }

    try {
      await authRepository.sendPasswordResetEmail(email: cleanEmail);
      return null;
    } catch (e) {
      final str = e.toString();
      if (str.contains('rate limit') ||
          str.contains('Rate limit') ||
          str.contains('too many') ||
          str.contains('429')) {
        return 'Terlalu banyak permintaan. Tunggu sebentar, lalu coba lagi.';
      }
      if (str.contains('Network') || str.contains('SocketException')) {
        return 'Koneksi internet bermasalah. Periksa koneksi Anda.';
      }
      return 'Tautan reset belum bisa dikirim. Coba lagi sebentar.';
    }
  }

  /// Simpan kata sandi baru setelah tautan reset dari email dibuka.
  /// Aturannya sama persis dengan pendaftaran: minimal 8 karakter,
  /// ada huruf dan angka, konfirmasi harus cocok.
  Future<bool> updatePasswordAfterRecovery({
    required String password,
    required String confirmPassword,
  }) async {
    if (password.length < 8) {
      _errorMessage = 'Kata sandi minimal 8 karakter.';
      notifyListeners();
      return false;
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password)) {
      _errorMessage = 'Kata sandi harus ada huruf dan angka.';
      notifyListeners();
      return false;
    }
    if (password != confirmPassword) {
      _errorMessage = 'Konfirmasi kata sandi tidak cocok.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await authRepository.updatePasswordAfterRecovery(
        newPassword: password,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = _parseRecoveryErrorMessage(e);
      notifyListeners();
      return false;
    }
  }

  String _parseRecoveryErrorMessage(dynamic error) {
    final str = error.toString();
    if (str.contains('Password should be at least')) {
      return 'Kata sandi minimal harus 8 karakter, ada huruf dan angka.';
    }
    if (str.contains('Password should contain')) {
      return 'Kata sandi harus ada huruf dan angka.';
    }
    if (str.contains('same as the old password') ||
        str.contains('same_password')) {
      return 'Kata sandi baru tidak boleh sama dengan kata sandi lama.';
    }
    if (str.contains('session') ||
        str.contains('Session') ||
        str.contains('expired') ||
        str.contains('invalid claim')) {
      return 'Sesi reset sudah kedaluwarsa. Minta tautan reset baru lewat "Lupa Kata Sandi?".';
    }
    if (str.contains('Network') || str.contains('SocketException')) {
      return 'Koneksi internet bermasalah. Periksa koneksi Anda.';
    }
    return 'Kata sandi baru belum bisa disimpan. Coba lagi sebentar.';
  }

  String _parseErrorMessage(dynamic error) {
    final str = error.toString();
    if (str.contains('Invalid login credentials') ||
        str.contains('invalid_grant') ||
        str.contains('tidak cocok')) {
      return 'Email atau kata sandi tidak cocok. Silakan periksa kembali.';
    }
    if (str.contains('User already registered') ||
        str.contains('already_registered')) {
      return 'Email ini sudah terdaftar. Silakan langsung masuk.';
    }
    if (str.contains('Password should be at least')) {
      return 'Kata sandi minimal harus 8 karakter, ada huruf dan angka.';
    }
    if (str.contains('Password should contain')) {
      return 'Kata sandi harus ada huruf dan angka.';
    }
    if (str.contains('Network') || str.contains('SocketException')) {
      return 'Koneksi internet bermasalah. Periksa koneksi Anda.';
    }
    return 'Terjadi kendala autentikasi: ${str.replaceAll('Exception:', '').trim()}';
  }
}
