// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

// Elemen video kamera web yang sedang tampil. Preview Penerjemah di
// web berjalan lewat getUserMedia ini bila CameraController paket
// camera tidak terinisialisasi (izin permission_handler di web tidak
// granted), jadi pengambil gambar harus bisa membaca bingkai dari
// elemen video ini — sebelumnya preview tampil tapi Cek Isyarat
// selalu gagal "Kamera belum aktif" karena hanya CameraController
// yang bisa takePicture.
html.VideoElement? _videoKameraAktif;

/// Ambil satu bingkai dari video kamera web sebagai JPEG.
/// Mengembalikan null bila kamera web belum tampil/berjalan.
Future<Uint8List?> ambilBingkaiKameraJpeg() async {
  final video = _videoKameraAktif;
  if (video == null || video.readyState < 2) return null;
  final lebar = video.videoWidth;
  final tinggi = video.videoHeight;
  if (lebar == 0 || tinggi == 0) return null;
  final kanvas = html.CanvasElement(width: lebar, height: tinggi);
  final konteks = kanvas.context2D;
  konteks.drawImageScaled(video, 0, 0, lebar, tinggi);
  final dataUrl = kanvas.toDataUrl('image/jpeg', 0.85);
  final koma = dataUrl.indexOf(',');
  if (koma < 0) return null;
  return base64Decode(dataUrl.substring(koma + 1));
}

Widget buildCameraFeedPlatformView({
  Key? key,
  required bool isFrontCamera,
  required ValueChanged<String>? onError,
  required VoidCallback? onCameraReady,
}) {
  return _WebCameraFeedView(
    key: key,
    isFrontCamera: isFrontCamera,
    onError: onError,
    onCameraReady: onCameraReady,
  );
}

class _WebCameraFeedView extends StatefulWidget {
  final bool isFrontCamera;
  final ValueChanged<String>? onError;
  final VoidCallback? onCameraReady;

  const _WebCameraFeedView({
    super.key,
    required this.isFrontCamera,
    this.onError,
    this.onCameraReady,
  });

  @override
  State<_WebCameraFeedView> createState() => _WebCameraFeedViewState();
}

class _WebCameraFeedViewState extends State<_WebCameraFeedView> {
  late final String _viewId;
  late final html.VideoElement _videoElement;
  html.MediaStream? _mediaStream;

  @override
  void initState() {
    super.initState();
    _viewId = 'camera-feed-view-${DateTime.now().microsecondsSinceEpoch}-$hashCode';
    _videoElement = html.VideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..setAttribute('webkit-playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      // Pangkasan cover terpusat, sama persis hitungan kerangka
      // di translator_view (skala terbesar, gambar terpusat).
      ..style.objectPosition = '50% 50%'
      // Cermin kamera depan hanya tampilan (scaleX -1 di bawah);
      // MediaPipe membaca elemen video yang sama tanpa cermin,
      // dan kerangka dicerminkan sekali (1-x) supaya menempel.
      // Di web tidak ada rotasi sensor: getUserMedia memberi
      // bingkai tegak sesuai videoWidth/videoHeight, jadi
      // sensorOrientation/CameraImage Android tidak berlaku.
      ..style.transformOrigin = '50% 50%'
      ..setAttribute('data-koneksibi-kamera', 'tampil');

    _updateMirrorEffect();

    ui_web.platformViewRegistry.registerViewFactory(
      _viewId,
      (int viewId) => _videoElement,
    );

    _initCamera();
  }

  void _updateMirrorEffect() {
    if (widget.isFrontCamera) {
      _videoElement.style.transform = 'scaleX(-1)';
    } else {
      _videoElement.style.transform = 'none';
    }
  }

  @override
  void didUpdateWidget(covariant _WebCameraFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFrontCamera != widget.isFrontCamera) {
      _updateMirrorEffect();
      _restartCamera();
    }
  }

  Future<void> _restartCamera() async {
    _stopCamera();
    await _initCamera();
  }

  void _stopCamera() {
    if (_mediaStream != null) {
      for (final track in _mediaStream!.getTracks()) {
        track.stop();
      }
      _mediaStream = null;
    }
    _videoElement.srcObject = null;
  }

  Future<void> _initCamera() async {
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      final isSecure = html.window.isSecureContext ?? false;
      final msg = isSecure
          ? 'Browser tidak mendukung akses kamera (MediaDevices API).'
          : 'Akses kamera pada handphone membutuhkan HTTPS atau localhost. Buka via localhost atau aktifkan izin di browser.';
      widget.onError?.call(msg);
      return;
    }

    try {
      final facingMode = widget.isFrontCamera ? 'user' : 'environment';
      final constraints = {
        'video': {
          'facingMode': {'ideal': facingMode},
          // 960x540 cukup tajam untuk titik tangan/badan dan jauh
          // lebih ringan diproses tiap bingkai daripada 1280x720;
          // gambar dipangkas mengisi bingkai kotak (object-fit: cover).
          'width': {'ideal': 960},
          'height': {'ideal': 540},
          'frameRate': {'ideal': 30},
        },
        'audio': false,
      };

      final stream = await mediaDevices.getUserMedia(constraints);
      if (!mounted) {
        for (final track in stream.getTracks()) {
          track.stop();
        }
        return;
      }

      _mediaStream = stream;
      _videoElement.srcObject = stream;
      _videoKameraAktif = _videoElement;
      await _videoElement.play();

      if (mounted) {
        widget.onCameraReady?.call();
      }
    } catch (e) {
      String errorMessage = 'Tidak dapat membuka kamera: $e';
      if (e.toString().contains('NotAllowedError') || e.toString().contains('PermissionDeniedError')) {
        errorMessage = 'Izin kamera ditolak. Mohon izinkan akses kamera di bilah alamat browser Anda.';
      } else if (e.toString().contains('NotFoundError') || e.toString().contains('DevicesNotFoundError')) {
        errorMessage = 'Perangkat kamera tidak ditemukan pada handphone/komputer ini.';
      } else if (e.toString().contains('NotReadableError') || e.toString().contains('TrackStartError')) {
        errorMessage = 'Kamera sedang digunakan oleh aplikasi lain.';
      }

      if (mounted) {
        widget.onError?.call(errorMessage);
      }
    }
  }

  @override
  void dispose() {
    if (_videoKameraAktif == _videoElement) {
      _videoKameraAktif = null;
    }
    _stopCamera();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
