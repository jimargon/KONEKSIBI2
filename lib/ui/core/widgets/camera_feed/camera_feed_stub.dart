import 'dart:typed_data';
import 'package:flutter/material.dart';

Widget buildCameraFeedPlatformView({
  Key? key,
  required bool isFrontCamera,
  required ValueChanged<String>? onError,
  required VoidCallback? onCameraReady,
}) {
  return const _StubCameraFeedView();
}

class _StubCameraFeedView extends StatelessWidget {
  const _StubCameraFeedView();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0F172A),
      child: Center(
        child: Icon(
          Icons.videocam_outlined,
          size: 64,
          color: Colors.white.withValues(alpha: 0.3),
        ),
      ),
    );
  }
}


/// Di luar web tidak ada elemen video getUserMedia; pengambilan
/// gambar memakai CameraController di halaman pemilik.
Future<Uint8List?> ambilBingkaiKameraJpeg() async => null;
