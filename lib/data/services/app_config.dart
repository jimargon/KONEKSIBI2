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

  /// Alamat server deteksi isyarat asli (Tahap 3).
  /// 10.0.2.2 adalah localhost laptop kalau aplikasi dijalankan dari
  /// emulator Android. Kalau dijalankan di HP asli, pakai IP laptop di
  /// WiFi yang sama, contoh:
  /// flutter run --dart-define SERVER_URL=http://192.168.1.10:8000
  static const String serverBaseUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// True kalau alamat server sudah diisi dengan nilai yang valid
  /// (bukan placeholder dan diawali http/https).
  static bool get isServerConfigured =>
      serverBaseUrl.isNotEmpty &&
      !serverBaseUrl.contains('YOUR_SERVER') &&
      (serverBaseUrl.startsWith('http://') ||
          serverBaseUrl.startsWith('https://'));

  /// Default Base URL MockAPI (sebagai alternatif fallback / tes lokal)
  static const String defaultMockApiBaseUrl = 'https://67265551302d03037e6da496.mockapi.io/api/v1';

  /// Batas waktu koneksi dan penerimaan respons (PRD Bagian 11: 10 detik)
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 10);

  /// Default ambang batas keyakinan model inferensi (PRD F4: 0.7)
  static const double defaultConfidenceThreshold = 0.7;
}
