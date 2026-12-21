import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'data/repositories/user_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/app_config.dart';
import 'data/services/database_service.dart';
import 'data/services/local_storage_service.dart';
import 'data/services/supabase_service.dart';
import 'data/services/tautan_reset.dart';
import 'di/injection.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Inisialisasi Storage Lokal, Database SQLite, & Klien API Dasar
  final prefs = await SharedPreferences.getInstance();
  final localStorageService = LocalStorageService(prefs);
  final databaseService = DatabaseService();
  await databaseService.migrateFromLocalStorage(localStorageService);
  final userRepository = UserRepository(
    databaseService: databaseService,
  );
  final apiClient = ApiClient();

  // Tautan reset kata sandi dari email (21 Des 2026): tokennya
  // ditangkap web/index.html sebelum Flutter/Supabase membersihkan
  // fragment alamat. Peristiwa passwordRecovery dari Supabase
  // terbit saat inisialisasi, sebelum gerbang aplikasi sempat
  // mendengarkan, jadi tanda ini diteruskan ke gerbang supaya
  // formulir kata sandi baru yang tampil, bukan halaman masuk.
  final tautanReset = ambilTautanResetTersimpan();
  var mulaiDariReset = false;
  var tautanResetKedaluwarsa = false;
  if (tautanReset != null && tautanReset.isNotEmpty) {
    Map<String, String> params = const {};
    try {
      params = Uri.splitQueryString(tautanReset);
    } catch (_) {}
    if (params.containsKey('error') ||
        params.containsKey('error_code')) {
      tautanResetKedaluwarsa = true;
    } else if (params['type'] == 'recovery') {
      mulaiDariReset = true;
    }
  }
  // Tautan lama model PKCE mendarat dengan ?code=... dan hanya
  // bisa ditukar di browser yang sama dengan saat meminta reset.
  // Kalau sesudah inisialisasi tidak ada sesi, tautan itu tidak
  // bisa dipakai di browser ini: beri tahu minta tautan baru.
  final adaKodeTautanLama = Uri.base.queryParameters.containsKey('code');

  // 2. Inisialisasi Supabase (Opsi A) jika URL telah dikonfigurasi
  SupabaseService? supabaseService;
  final isSupabaseConfigured = !AppConfig.supabaseUrl.contains('YOUR_PROJECT_REF') &&
      !AppConfig.supabaseAnonKey.contains('YOUR_SUPABASE_ANON_KEY');

  if (isSupabaseConfigured) {
    try {
      // ignore: deprecated_member_use
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: AppConfig.supabaseAnonKey,
        // Alur implicit (21 Des 2026): tautan reset email membawa
        // token langsung di fragment, jadi bisa dibuka di browser
        // atau perangkat mana pun. Alur bawaan PKCE hanya bisa
        // ditukar di browser yang sama dengan saat meminta reset;
        // dibuka di tempat lain, pengguna mendarat di halaman
        // masuk tanpa formulir kata sandi baru.
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.implicit,
        ),
      );
      supabaseService = SupabaseService(Supabase.instance.client, localStorageService);

      // Tegakkan sesi pemulihan dari token tautan yang ditangkap
      // web/index.html, kalau Supabase belum menegakkannya sendiri
      // dari alamat (fragment sudah dirapikan script penangkap).
      if (mulaiDariReset &&
          tautanReset != null &&
          Supabase.instance.client.auth.currentSession == null) {
        try {
          await Supabase.instance.client.auth.getSessionFromUrl(
            Uri.parse('https://koneksibi.vercel.app/#$tautanReset'),
          );
        } catch (_) {
          mulaiDariReset = false;
          tautanResetKedaluwarsa = true;
        }
      }
      if (adaKodeTautanLama &&
          !mulaiDariReset &&
          Supabase.instance.client.auth.currentSession == null) {
        tautanResetKedaluwarsa = true;
      }
    } catch (_) {
      // Graceful fallback jika belum terhubung. Tautan reset yang
      // belum sempat ditegakkan sesinya dianggap kedaluwarsa,
      // supaya pengguna meminta tautan baru, bukan mengisi
      // formulir yang pasti gagal disimpan.
      if (mulaiDariReset) {
        mulaiDariReset = false;
        tautanResetKedaluwarsa = true;
      }
    }
  }

  runApp(
    AppInjection(
      localStorageService: localStorageService,
      apiClient: apiClient,
      supabaseService: supabaseService,
      databaseService: databaseService,
      userRepository: userRepository,
      child: IsyaratApp(
        mulaiDariReset: mulaiDariReset,
        tautanResetKedaluwarsa: tautanResetKedaluwarsa,
      ),
    ),
  );
}
