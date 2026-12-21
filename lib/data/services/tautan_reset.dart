/// Pembaca token tautan reset kata sandi yang ditangkap
/// web/index.html sebelum Flutter/Supabase membersihkan fragment
/// alamat. Di luar web tidak ada tautan seperti ini.
export 'tautan_reset_stub.dart'
    if (dart.library.js_interop) 'tautan_reset_web.dart';
