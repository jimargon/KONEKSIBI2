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
    // Supaya waktu belajar hari ini tersimpan di SharedPreferences
    // dan tahan reload di Web (lihat UserRepository).
    storage: localStorageService,
  );
  final apiClient = ApiClient();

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
      );
      supabaseService = SupabaseService(Supabase.instance.client, localStorageService);
    } catch (_) {
      // Graceful fallback jika belum terhubung
    }
  }

  runApp(
    AppInjection(
      localStorageService: localStorageService,
      apiClient: apiClient,
      supabaseService: supabaseService,
      databaseService: databaseService,
      userRepository: userRepository,
      child: const IsyaratApp(),
    ),
  );
}
