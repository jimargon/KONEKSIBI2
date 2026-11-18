import 'package:flutter/material.dart';
import 'package:isyarat/data/services/gesture_detection_service.dart';
import 'package:isyarat/ui/core/theme/app_colors.dart';

/// Painter kanvas untuk merender kerangka sendi tangan (21 landmark),
/// garis tulang, titik aksen ujung jari, serta bingkai bantu pembatas (bounding box).
class HandSkeletonPainter extends CustomPainter {
  final HandSkeletonData? skeletonData;
  final bool showBoundingBox;
  final bool isMatched;

  HandSkeletonPainter({
    required this.skeletonData,
    this.showBoundingBox = true,
    this.isMatched = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (skeletonData == null || skeletonData!.landmarks.isEmpty) {
      if (showBoundingBox) {
        _drawAssistiveFrame(canvas, size, const Rect.fromLTWH(0.2, 0.25, 0.6, 0.5));
      }
      return;
    }

    final landmarks = skeletonData!.landmarks;

    Offset toPixel(HandLandmark lm) => Offset(lm.x * size.width, lm.y * size.height);

    // 1. Gambar jejak gerakan melengkung (Motion Sweep Trail)
    final trailPaint = Paint()
      ..color = AppColors.secondary.withValues(alpha: 0.85)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final trailPath = Path();
    trailPath.moveTo(size.width * 0.40, size.height * 0.48);
    trailPath.quadraticBezierTo(
      size.width * 0.55,
      size.height * 0.44,
      size.width * 0.68,
      size.height * 0.53,
    );
    canvas.drawPath(trailPath, trailPaint);

    // 2. Gambar tulang koneksi (Bone lines)
    final bonePaint = Paint()
      ..color = isMatched ? AppColors.primary : const Color(0xFF00837B)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final jointBonePaint = Paint()
      ..color = const Color(0xFF65D9CE)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final conn in HandSkeletonData.connections) {
      if (conn[0] < landmarks.length && conn[1] < landmarks.length) {
        final p1 = toPixel(landmarks[conn[0]]);
        final p2 = toPixel(landmarks[conn[1]]);
        final isFingerBone = conn[0] > 1;
        canvas.drawLine(p1, p2, isFingerBone ? jointBonePaint : bonePaint);
      }
    }

    // 3. Gambar sendi-sendi (Joint Nodes)
    final knucklePaint = Paint()
      ..color = const Color(0xFF006761)
      ..style = PaintingStyle.fill;

    final knuckleBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final midNodePaint = Paint()
      ..color = const Color(0xFF65D9CE)
      ..style = PaintingStyle.fill;

    final fingertipPaint = Paint()
      ..color = const Color(0xFFFE893C)
      ..style = PaintingStyle.fill;

    final fingertipBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < landmarks.length; i++) {
      final pos = toPixel(landmarks[i]);

      if (i == 0) {
        canvas.drawCircle(pos, 7.0, fingertipPaint);
        canvas.drawCircle(pos, 7.0, fingertipBorderPaint);
      } else if (HandSkeletonData.fingertips.contains(i)) {
        canvas.drawCircle(pos, 6.5, fingertipPaint);
        canvas.drawCircle(pos, 6.5, fingertipBorderPaint);
      } else if (HandSkeletonData.knuckles.contains(i)) {
        canvas.drawCircle(pos, 5.0, knucklePaint);
        canvas.drawCircle(pos, 5.0, knuckleBorderPaint);
      } else {
        canvas.drawCircle(pos, 4.5, midNodePaint);
      }
    }

    // 4. Gambar bingkai bantu assistif
    if (showBoundingBox) {
      _drawAssistiveFrame(canvas, size, skeletonData!.boundingBox);
    }
  }

  void _drawAssistiveFrame(Canvas canvas, Size size, Rect normRect) {
    final rect = Rect.fromLTRB(
      normRect.left * size.width,
      normRect.top * size.height,
      normRect.right * size.width,
      normRect.bottom * size.height,
    );

    final borderPaint = Paint()
      ..color = (isMatched ? AppColors.primary : const Color(0xFF65D9CE)).withValues(alpha: 0.8)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(24));
    canvas.drawRRect(rrect, borderPaint);

    final cornerPaint = Paint()
      ..color = isMatched ? AppColors.secondary : AppColors.primary
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const cornerLen = 18.0;

    canvas.drawLine(Offset(rect.left - 2, rect.top), Offset(rect.left + cornerLen, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.top - 2), Offset(rect.left, rect.top + cornerLen), cornerPaint);

    canvas.drawLine(Offset(rect.right + 2, rect.top), Offset(rect.right - cornerLen, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.top - 2), Offset(rect.right, rect.top + cornerLen), cornerPaint);

    canvas.drawLine(Offset(rect.left - 2, rect.bottom), Offset(rect.left + cornerLen, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.bottom + 2), Offset(rect.left, rect.bottom - cornerLen), cornerPaint);

    canvas.drawLine(Offset(rect.right + 2, rect.bottom), Offset(rect.right - cornerLen, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.bottom + 2), Offset(rect.right, rect.bottom - cornerLen), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant HandSkeletonPainter oldDelegate) {
    return oldDelegate.skeletonData != skeletonData ||
        oldDelegate.showBoundingBox != showBoundingBox ||
        oldDelegate.isMatched != isMatched;
  }
}

