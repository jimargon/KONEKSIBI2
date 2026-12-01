/// Konfigurasi aplikasi & Backend (Supabase) sesuai PRD Isyarat v3.1
class AppConfig {
  AppConfig._();

  /// Konfigurasi Supabase.
  /// Isi lewat --dart-define saat jalan, contoh:
  /// flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=xxx
  /// Kalau tidak diisi, aplikasi jalan dalam mode lokal (tanpa Supabase),
  /// karena main.dart akan cek placeholder di bawah ini.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://YOUR_PROJECT_REF.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'YOUR_SUPABASE_ANON_KEY',
  );

  /// True kalau URL dan kunci Supabase sudah diisi dengan nilai asli.
  static bool get isSupabaseConfigured =>
      !supabaseUrl.contains('YOUR_PROJECT_REF') &&
      !supabaseAnonKey.contains('YOUR_SUPABASE_ANON_KEY');

  /// Default Base URL MockAPI (sebagai alternatif fallback / tes lokal)
  static const String defaultMockApiBaseUrl = 'https://67265551302d03037e6da496.mockapi.io/api/v1';

  /// Batas waktu koneksi dan penerimaan respons (PRD Bagian 11: 10 detik)
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);

  /// Default ambang batas keyakinan model inferensi (PRD F4: 0.7)
  static const double defaultConfidenceThreshold = 0.7;
}
