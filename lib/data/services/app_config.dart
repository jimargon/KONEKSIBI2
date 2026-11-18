import '../../config/secrets.dart';

/// Konfigurasi aplikasi & Backend (Supabase) sesuai PRD Isyarat v3.1
class AppConfig {
  AppConfig._();

  /// Konfigurasi Supabase (dibaca dari secrets.dart yang di-ignore git atau --dart-define)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: AppSecrets.supabaseUrl,
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: AppSecrets.supabaseAnonKey,
  );

  /// Default Base URL MockAPI (sebagai alternatif fallback / tes lokal)
  static const String defaultMockApiBaseUrl = 'https://67265551302d03037e6da496.mockapi.io/api/v1';

  /// Batas waktu koneksi dan penerimaan respons (PRD Bagian 11: 10 detik)
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);

  /// Default ambang batas keyakinan model inferensi (PRD F4: 0.7)
  static const double defaultConfidenceThreshold = 0.7;
}
