import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../data/models/user_dto.dart';
import '../../../../domain/models/quiz_history.dart';
import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/repositories/lesson_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../data/services/local_storage_service.dart';
import '../../../../data/services/profile_sync.dart';
import '../../../../data/services/supabase_service.dart';
import '../../auth/view_models/auth_view_model.dart';

/// ViewModel Profil (redesain 10 Des 2026): profil berisi identitas yang
/// BISA DIEDIT — foto, nama, nomor HP, jenis kelamin. Email hanya
/// ditampilkan (dari pendaftaran, tidak bisa diubah). Tanpa bio.
/// Tanpa XP, level, streak, lencana, dan waktu belajar (dihapus).
///
/// Alur edit: buka halaman edit → ubah → simpan → tersimpan di Supabase
/// (tabel profiles + foto di Storage bucket 'avatars') → tampil langsung
/// tanpa reload (notifyListeners) dan tetap tersimpan setelah reload
/// (dibaca ulang dari Supabase di loadProfile).
class ProfileViewModel extends ChangeNotifier {
  final AuthRepository authRepository;
  final SupabaseService? supabaseService;
  final LessonRepository? lessonRepository;
  final UserRepository? userRepository;
  final LocalStorageService storageService;
  // AuthViewModel dipakai untuk memberitahu Beranda saat profil
  // diubah (nama/foto baru) — lihat saveProfile. Boleh null
  // (mis. di tes) supaya konstruktor lama tetap jalan.
  final AuthViewModel? authViewModel;

  ProfileViewModel({
    required this.authRepository,
    this.supabaseService,
    this.lessonRepository,
    this.userRepository,
    required this.storageService,
    this.authViewModel,
  }) {
    // Profil hidup di IndexedStack dan tidak dibuat ulang saat pindah
    // tab: dengarkan sinyal perubahan progres (misalnya setelah kuis
    // selesai) supaya penguasaan modul langsung dimuat ulang dari
    // Supabase.
    ProfileSync.version.addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    _loadSilently();
  }

  @override
  void dispose() {
    ProfileSync.version.removeListener(_onProfileChanged);
    super.dispose();
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // --- Data identitas (dari tabel profiles di Supabase) ---
  String _nama = '';
  String get nama => _nama;

  String _email = '';
  String get email => _email;

  String? _avatarUrl;
  String? get avatarUrl => _avatarUrl;

  String _phone = '';
  String get phone => _phone;

  String? _gender;
  String? get gender => _gender;

  String _joinedText = '';
  String get joinedText => _joinedText;

  // --- Progres belajar per modul (bukan gamifikasi) ---
  // Kunci dari LessonRepository.getModuleMasteryStats():
  // bisindoMasteryPercentage, fingerAlphabetPercentage,
  // dailySignPercentage, deafConversationPercentage.
  Map<String, int> _mastery = {};
  Map<String, int> get mastery => _mastery;

  int get bisindoMastery => _mastery['bisindoMasteryPercentage'] ?? 0;
  int get fingerAlphabetMastery => _mastery['fingerAlphabetPercentage'] ?? 0;
  int get dailySignMastery => _mastery['dailySignPercentage'] ?? 0;
  int get conversationMastery => _mastery['deafConversationPercentage'] ?? 0;

  // Riwayat kuis: 5 terbaru untuk kartu Profil.
  List<QuizHistory> _quizHistory = [];
  List<QuizHistory> get quizHistory => _quizHistory;

  int _movementAccuracyPercentage = 0;
  int get movementAccuracyPercentage => _movementAccuracyPercentage;

  // --- Kelengkapan profil (foto, nama, nomor HP, jenis kelamin) ---
  // Email selalu terisi dari pendaftaran, jadi tidak dihitung.
  int get completedFields {
    var n = 0;
    if (_avatarUrl != null && _avatarUrl!.isNotEmpty) n++;
    if (_nama.trim().isNotEmpty) n++;
    if (_phone.trim().isNotEmpty) n++;
    if (_gender != null && _gender!.isNotEmpty) n++;
    return n;
  }

  static const int totalProfileFields = 4;

  double get completenessFraction => completedFields / totalProfileFields;

  bool get isProfileComplete => completedFields >= totalProfileFields;

  List<String> get missingFields {
    final missing = <String>[];
    if (_avatarUrl == null || _avatarUrl!.isEmpty) {
      missing.add('Foto profil');
    }
    if (_nama.trim().isEmpty) missing.add('Nama');
    if (_phone.trim().isEmpty) missing.add('Nomor HP');
    if (_gender == null || _gender!.isEmpty) missing.add('Jenis kelamin');
    return missing;
  }

  /// Muat profil dari Supabase + progres modul. Dipanggil saat halaman
  /// Profil dibuka (dan setelah menyimpan, supaya tampil langsung).
  Future<void> loadProfile() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    await _loadData();
    _isLoading = false;
    notifyListeners();
  }

  /// Muat ulang tanpa spinner (untuk sinyal ProfileSync).
  Future<void> _loadSilently() async {
    await _loadData();
    notifyListeners();
  }

  Future<void> _loadData() async {
    final currentUser = authRepository.currentUser;
    _nama = currentUser?.nama ?? '';
    _email = currentUser?.email ?? '';

    try {
      final profile = await supabaseService?.getProfile();
      if (profile != null) {
        final rowNama = profile['nama']?.toString().trim() ?? '';
        if (rowNama.isNotEmpty) _nama = rowNama;
        final rowEmail = profile['email']?.toString().trim() ?? '';
        if (rowEmail.isNotEmpty) _email = rowEmail;
        final rowAvatar = profile['foto_url']?.toString().trim() ?? '';
        _avatarUrl = rowAvatar.isEmpty ? null : rowAvatar;
        _phone = profile['nomor_hp']?.toString().trim() ?? '';
        final rowGender = profile['jenis_kelamin']?.toString().trim() ?? '';
        _gender = rowGender.isEmpty ? null : rowGender;
        _joinedText = _formatJoined(profile['dibuat_pada']?.toString());
      }
    } catch (e) {
      debugPrint('ProfileViewModel.loadProfile (profil) gagal: $e');
    }

    // Progres belajar per modul — tetap ditampilkan karena ini progres
    // belajar, bukan gamifikasi. Tidak bergantung pada XP/streak/lencana.
    try {
      if (lessonRepository != null) {
        _mastery = await lessonRepository!.getModuleMasteryStats();
      }
    } catch (e) {
      debugPrint('ProfileViewModel.loadProfile (mastery) gagal: $e');
    }

    // Riwayat kuis 5 terbaru (tabel riwayat_kuis). Tabel belum
    // dibuat / gagal ambil = daftar kosong, Profil tetap tampil.
    try {
      final rows = await supabaseService?.getQuizHistory(limit: 5);
      _quizHistory =
          (rows ?? const []).map(QuizHistory.fromRow).toList();
    } catch (e) {
      debugPrint('ProfileViewModel.loadProfile (riwayat kuis) gagal: $e');
      _quizHistory = [];
    }

    // Akurasi gerakan dari riwayat latihan kamera (lokal).
    try {
      if (userRepository != null && currentUser != null) {
        final stats =
            await userRepository!.getPracticeAccuracyStats(currentUser.id);
        _movementAccuracyPercentage =
            (stats['movementAccuracyPercentage'] as num?)?.toInt() ?? 0;
      }
    } catch (e) {
      debugPrint('ProfileViewModel.loadProfile (akurasi) gagal: $e');
    }
  }

  /// Simpan perubahan profil ke Supabase. Foto (kalau dipilih yang
  /// baru) diunggah dulu ke Storage bucket 'avatars'; URL-nya yang
  /// disimpan di profil. Mengembalikan true kalau tersimpan.
  /// Setelah berhasil, state diperbarui langsung (tampil tanpa reload)
  /// dan nama di cache lokal juga diperbarui supaya sapaan "Halo, ..."
  /// di Beranda langsung memakai nama baru.
  Future<bool> saveProfile({
    required String nama,
    required String phone,
    required String? gender,
    XFile? avatarFile,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    String? newAvatarUrl;
    if (avatarFile != null && supabaseService != null) {
      try {
        final bytes = await avatarFile.readAsBytes();
        newAvatarUrl = await supabaseService!.uploadAvatar(
          bytes: bytes,
          fileName: avatarFile.name,
        );
        if (newAvatarUrl == null) {
          _isSaving = false;
          _errorMessage =
              'Foto gagal diunggah. Periksa koneksi dan pastikan bucket '
              "'avatars' sudah dibuat di dashboard Supabase.";
          notifyListeners();
          return false;
        }
      } catch (e) {
        _isSaving = false;
        _errorMessage = 'Foto gagal diunggah: $e';
        notifyListeners();
        return false;
      }
    }

    bool ok = false;
    if (supabaseService != null) {
      ok = await supabaseService!.updateProfile(
        nama: nama.trim(),
        phone: phone.trim(),
        gender: gender,
        avatarUrl: newAvatarUrl,
      );
    }
    if (!ok) {
      _isSaving = false;
      _errorMessage =
          'Profil gagal disimpan. Periksa koneksi lalu coba lagi.';
      notifyListeners();
      return false;
    }

    // Berhasil tersimpan di server — perbarui tampilan langsung.
    _nama = nama.trim();
    _phone = phone.trim();
    _gender = gender;
    if (newAvatarUrl != null) _avatarUrl = newAvatarUrl;

    // Nama baru juga disimpan ke cache sesi lokal, supaya sapaan di
    // Beranda dan nama di mana pun langsung berubah tanpa reload.
    // Foto baru ikut disimpan di cache (UserDto membawa avatarUrl).
    try {
      final cached = storageService.getUser();
      if (cached != null) {
        await storageService.saveUser(
          UserDto(
            id: cached.id,
            nama: _nama,
            email: cached.email,
            passwordHash: cached.passwordHash,
            dibuatPada: cached.dibuatPada,
            avatarUrl: _avatarUrl,
          ),
        );
      }
    } catch (_) {}

    // Beritahu AuthViewModel supaya sapaan + avatar di Beranda
    // langsung memakai nama/foto baru tanpa reload. Sebelumnya
    // hanya cache lokal yang diperbarui, tapi Beranda membaca
    // pengguna dari AuthViewModel (data saat login) yang tidak
    // pernah diperbarui setelah login — di situlah rantai
    // pembaruan dari Ubah Profil ke Beranda putus.
    try {
      authViewModel?.updateCurrentUser(nama: _nama, avatarUrl: _avatarUrl);
    } catch (_) {}

    _isSaving = false;
    notifyListeners();
    return true;
  }

  /// Hapus foto profil (keputusan Azis 18 Des 2026). File di bucket
  /// 'avatars' dan foto_url di tabel profil dihapus lewat
  /// SupabaseService; tampilan Profil dan Beranda langsung kembali
  /// ke huruf awal nama tanpa muat ulang, dan kelengkapan profil
  /// ikut turun karena dihitung dari _avatarUrl. Mengembalikan
  /// true kalau berhasil; kalau gagal foto tidak berubah.
  Future<bool> deletePhoto() async {
    final url = _avatarUrl;
    if (url == null || url.isEmpty || supabaseService == null) {
      return false;
    }
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    final ok = await supabaseService!.deleteAvatar(url);
    if (!ok) {
      _isSaving = false;
      _errorMessage =
          'Foto gagal dihapus. Periksa koneksi lalu coba lagi.';
      notifyListeners();
      return false;
    }

    _avatarUrl = null;

    // Cache sesi lokal ikut dikosongkan fotonya.
    try {
      final cached = storageService.getUser();
      if (cached != null) {
        await storageService.saveUser(
          UserDto(
            id: cached.id,
            nama: _nama,
            email: cached.email,
            passwordHash: cached.passwordHash,
            dibuatPada: cached.dibuatPada,
            avatarUrl: null,
          ),
        );
      }
    } catch (_) {}

    // Beranda langsung kembali ke huruf awal nama.
    try {
      authViewModel?.updateCurrentUser(nama: _nama, hapusFoto: true);
    } catch (_) {}

    _isSaving = false;
    notifyListeners();
    return true;
  }

  /// Keluar dari sesi (logout tetap ada — tidak dihapus redesain).
  Future<void> signOut() async {
    await authRepository.signOut();
  }

  static String _formatJoined(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return '';
    final date = DateTime.tryParse(createdAt);
    if (date == null) return '';
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return 'Bergabung ${months[date.month - 1]} ${date.year}';
  }
}
