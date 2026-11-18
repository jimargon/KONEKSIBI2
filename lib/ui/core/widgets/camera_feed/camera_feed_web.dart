// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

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
      ..style.objectFit = 'cover';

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
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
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
    _stopCamera();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewId);
  }
}
