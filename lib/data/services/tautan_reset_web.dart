import 'dart:js_interop';

@JS('sessionStorage.getItem')
external String? _ambilDariSession(String kunci);

@JS('sessionStorage.removeItem')
external void _hapusDariSession(String kunci);

/// Ambil fragment tautan reset yang disimpan web/index.html di
/// sessionStorage, lalu hapus supaya tidak dipakai ulang.
String? ambilTautanResetTersimpan() {
  try {
    final nilai = _ambilDariSession('koneksibi_tautan_reset');
    _hapusDariSession('koneksibi_tautan_reset');
    return nilai;
  } catch (_) {
    return null;
  }
}
