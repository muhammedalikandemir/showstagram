import 'dart:math' as math;

import 'package:flutter/material.dart';

class AnatomicalHeartPainter extends CustomPainter {
  AnatomicalHeartPainter({
    required this.isFilled,
    required this.iconColor,
    required this.beat,
  });

  final bool isFilled;
  final Color iconColor;
  final double beat;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final mainPath = Path()
      ..moveTo(w * 0.53, h * 0.97)
      ..cubicTo(w * 0.24, h * 0.88, w * 0.09, h * 0.61, w * 0.17, h * 0.37)
      ..cubicTo(w * 0.21, h * 0.25, w * 0.35, h * 0.18, w * 0.47, h * 0.33)
      ..cubicTo(w * 0.52, h * 0.18, w * 0.73, h * 0.13, w * 0.86, h * 0.28)
      ..cubicTo(w * 0.98, h * 0.43, w * 0.93, h * 0.67, w * 0.80, h * 0.79)
      ..cubicTo(w * 0.71, h * 0.88, w * 0.63, h * 0.93, w * 0.53, h * 0.97)
      ..close();

    final gradient = isFilled
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFF8A96), Color(0xFFD42036), Color(0xFF70020D)],
            stops: [0.0, 0.43, 1.0],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8E8E8), Color(0xFF838383), Color(0xFF242424)],
            stops: [0.0, 0.52, 1.0],
          );

    canvas.drawPath(
      mainPath.shift(Offset(w * 0.012, h * 0.016)),
      Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.black.withValues(alpha: 0.28),
    );

    canvas.drawPath(
      mainPath,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    canvas.save();
    canvas.clipPath(mainPath);

    final rightShade = Path()
      ..moveTo(w * 0.54, h * 0.08)
      ..cubicTo(w * 0.79, h * 0.19, w * 0.94, h * 0.43, w * 0.84, h * 0.95)
      ..lineTo(w * 1.05, h * 1.05)
      ..lineTo(w * 1.05, 0)
      ..close();
    canvas.drawPath(
      rightShade,
      Paint()..color = Colors.black.withValues(alpha: 0.26),
    );

    for (int i = 0; i < 10; i++) {
      final y = h * (0.16 + i * 0.055);
      canvas.drawLine(
        Offset(w * 0.20, y),
        Offset(w * 0.86, y + h * 0.03),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.06)
          ..strokeWidth = 0.8,
      );
    }

    canvas.drawPath(
      Path()
        ..moveTo(w * 0.34, h * 0.42)
        ..quadraticBezierTo(w * 0.43, h * 0.35, w * 0.49, h * 0.45),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.15 + (0.06 * (1 - beat))),
    );

    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.05
      ..color = isFilled
          ? const Color(0xFF3D0108).withValues(alpha: 0.72)
          : Colors.black.withValues(alpha: 0.66);

    canvas.drawPath(
      Path()
        ..moveTo(w * 0.52, h * 0.46)
        ..lineTo(w * 0.47, h * 0.61)
        ..lineTo(w * 0.38, h * 0.73),
      vein,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.57, h * 0.46)
        ..lineTo(w * 0.63, h * 0.58)
        ..lineTo(w * 0.69, h * 0.67),
      vein,
    );
    canvas.restore();

    final vesselPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isFilled ? const Color(0xFF5A0911) : const Color(0xFF333333);

    _drawVesselStump(
      canvas,
      center: Offset(w * 0.37, h * 0.16),
      width: w * 0.11,
      height: h * 0.19,
      angle: -0.48,
      paint: vesselPaint,
    );
    _drawVesselStump(
      canvas,
      center: Offset(w * 0.50, h * 0.10),
      width: w * 0.12,
      height: h * 0.24,
      angle: -0.02,
      paint: vesselPaint,
    );
    _drawVesselStump(
      canvas,
      center: Offset(w * 0.63, h * 0.15),
      width: w * 0.10,
      height: h * 0.16,
      angle: 0.36,
      paint: vesselPaint,
    );

    _drawChain(canvas, w, h, isFilled: isFilled);
  }

  void _drawVesselStump(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required double angle,
    required Paint paint,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      Radius.circular(width * 0.45),
    );
    canvas.drawRRect(rect, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -height * 0.48),
          width: width * 0.74,
          height: height * 0.20,
        ),
        Radius.circular(width * 0.3),
      ),
      Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.restore();
  }

  void _drawChain(Canvas canvas, double w, double h, {required bool isFilled}) {
    final linkStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..color = isFilled ? const Color(0xFF2B0A0F) : const Color(0xFF181818);
    final linkHighlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.62
      ..color = Colors.white.withValues(alpha: isFilled ? 0.20 : 0.24);

    void drawStrand({required Offset start, required Offset end, required int links}) {
      for (int i = 0; i < links; i++) {
        final t = links == 1 ? 0.0 : i / (links - 1);
        final cx = start.dx + (end.dx - start.dx) * t;
        final cy = start.dy + (end.dy - start.dy) * t;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(i.isEven ? 0.62 : -0.62);
        final link = Rect.fromCenter(center: Offset.zero, width: w * 0.15, height: h * 0.11);
        canvas.drawOval(link, linkStroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(-w * 0.008, -h * 0.006),
            width: w * 0.12,
            height: h * 0.08,
          ),
          linkHighlight,
        );
        canvas.restore();
      }
    }

    drawStrand(start: Offset(w * 0.14, h * 0.50), end: Offset(w * 0.88, h * 0.58), links: 6);
    drawStrand(start: Offset(w * 0.15, h * 0.58), end: Offset(w * 0.83, h * 0.47), links: 6);
  }

  @override
  bool shouldRepaint(covariant AnatomicalHeartPainter oldDelegate) {
    return oldDelegate.isFilled != isFilled ||
        oldDelegate.iconColor != iconColor ||
        oldDelegate.beat != beat;
  }
}

class RazorTonguePainter extends CustomPainter {
  RazorTonguePainter({required this.progress, required this.strokeColor});

  final double progress;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = progress;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = strokeColor.withValues(alpha: 0.9);

    final mouthCavity = Path()
      ..moveTo(w * 0.18, h * 0.50)
      ..quadraticBezierTo(w * 0.22, h * 0.20, w * 0.50, h * 0.22)
      ..quadraticBezierTo(w * 0.78, h * 0.20, w * 0.82, h * 0.50)
      ..quadraticBezierTo(w * 0.76, h * 0.90, w * 0.50, h * 0.92)
      ..quadraticBezierTo(w * 0.24, h * 0.90, w * 0.18, h * 0.50)
      ..close();
    canvas.drawPath(mouthCavity, Paint()..style = PaintingStyle.fill..color = const Color(0xFF020103));

    final upperLip = Path()
      ..moveTo(w * 0.23, h * 0.34)
      ..quadraticBezierTo(w * 0.35, h * 0.26, w * 0.50, h * 0.32)
      ..quadraticBezierTo(w * 0.65, h * 0.26, w * 0.77, h * 0.34)
      ..quadraticBezierTo(w * 0.65, h * 0.43, w * 0.50, h * 0.40)
      ..quadraticBezierTo(w * 0.35, h * 0.43, w * 0.23, h * 0.34)
      ..close();
    canvas.drawPath(
      upperLip,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF2F46), Color(0xFFB10018), Color(0xFF4C0008)],
        ).createShader(Rect.fromLTWH(w * 0.22, h * 0.26, w * 0.56, h * 0.18)),
    );
    canvas.drawPath(upperLip, outline);

    final lowerLip = Path()
      ..moveTo(w * 0.22, h * 0.69)
      ..quadraticBezierTo(w * 0.33, h * 0.84, w * 0.50, h * 0.86)
      ..quadraticBezierTo(w * 0.67, h * 0.84, w * 0.78, h * 0.69)
      ..quadraticBezierTo(w * 0.64, h * 0.73, w * 0.50, h * 0.76)
      ..quadraticBezierTo(w * 0.36, h * 0.73, w * 0.22, h * 0.69)
      ..close();
    canvas.drawPath(
      lowerLip,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF4058), Color(0xFFB70019), Color(0xFF5A000A)],
        ).createShader(Rect.fromLTWH(w * 0.21, h * 0.69, w * 0.58, h * 0.18)),
    );
    canvas.drawPath(lowerLip, outline);

    final toothPaint = Paint()..style = PaintingStyle.fill..color = const Color(0xFFFFFFFF);
    final toothShade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55
      ..color = const Color(0xFF200206).withValues(alpha: 0.7);

    for (final x in [0.33, 0.40, 0.47, 0.54, 0.61, 0.68]) {
      final topTooth = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (x - 0.025), h * 0.40, w * 0.05, h * 0.09),
        Radius.circular(w * 0.015),
      );
      final bottomTooth = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (x - 0.025), h * 0.70, w * 0.05, h * 0.09),
        Radius.circular(w * 0.015),
      );
      canvas.drawRRect(topTooth, toothPaint);
      canvas.drawRRect(topTooth, toothShade);
      canvas.drawRRect(bottomTooth, toothPaint);
      canvas.drawRRect(bottomTooth, toothShade);
    }

    final upperLeftFang = Path()
      ..moveTo(w * 0.28, h * 0.42)
      ..lineTo(w * 0.24, h * 0.57)
      ..lineTo(w * 0.32, h * 0.45)
      ..close();
    final upperRightFang = Path()
      ..moveTo(w * 0.72, h * 0.42)
      ..lineTo(w * 0.76, h * 0.57)
      ..lineTo(w * 0.68, h * 0.45)
      ..close();
    canvas.drawPath(upperLeftFang, toothPaint);
    canvas.drawPath(upperRightFang, toothPaint);
    canvas.drawPath(upperLeftFang, toothShade);
    canvas.drawPath(upperRightFang, toothShade);

    final tongue = Path()
      ..moveTo(w * 0.40, h * 0.73)
      ..quadraticBezierTo(w * 0.50, h * 0.63, w * 0.60, h * 0.73)
      ..quadraticBezierTo(w * 0.56, h * 0.79, w * 0.50, h * 0.81)
      ..quadraticBezierTo(w * 0.44, h * 0.79, w * 0.40, h * 0.73)
      ..close();
    canvas.drawPath(
      tongue,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF2C47), Color(0xFFCF001C), Color(0xFF6A000D)],
        ).createShader(Rect.fromLTWH(w * 0.39, h * 0.63, w * 0.22, h * 0.19)),
    );

    final sideGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFD1001E).withValues(alpha: 0.88);
    canvas.drawLine(Offset(w * 0.23, h * 0.54), Offset(w * 0.20, h * 0.79), sideGlow);
    canvas.drawLine(Offset(w * 0.77, h * 0.54), Offset(w * 0.80, h * 0.79), sideGlow);

    final bloodPaint = Paint()..style = PaintingStyle.fill..color = const Color(0xFFD1001E);
    final dripA = 0.09 + (t * 0.18);
    final dripB = 0.07 + (((t + 0.32) % 1.0) * 0.16);
    final dripC = 0.06 + (((t + 0.68) % 1.0) * 0.15);

    void drip(double x, double y, double len, double r) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - r * 0.34, y, r * 0.68, len),
          Radius.circular(r * 0.34),
        ),
        bloodPaint,
      );
      canvas.drawCircle(Offset(x, y + len + r * 0.52), r, bloodPaint);
    }

    drip(w * 0.43, h * 0.80, h * dripA, w * 0.036);
    drip(w * 0.50, h * 0.82, h * dripB, w * 0.040);
    drip(w * 0.57, h * 0.80, h * dripC, w * 0.034);
    drip(w * 0.24, h * 0.76, h * (0.04 + t * 0.08), w * 0.020);
    drip(w * 0.76, h * 0.76, h * (0.04 + ((t + 0.5) % 1.0) * 0.08), w * 0.020);
  }

  @override
  bool shouldRepaint(covariant RazorTonguePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.strokeColor != strokeColor;
  }
}

class ChainedHandsSharePainter extends CustomPainter {
  ChainedHandsSharePainter({required this.progress, required this.strokeColor});

  final double progress;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final swing = math.sin(progress * math.pi * 2) * (h * 0.025);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = strokeColor.withValues(alpha: 0.98);

    Path handPath({required double x, required bool mirrored}) {
      final dir = mirrored ? -1.0 : 1.0;
      return Path()
        ..moveTo(x, h * 0.66)
        ..quadraticBezierTo(x + (w * 0.07 * dir), h * 0.47, x + (w * 0.14 * dir), h * 0.57)
        ..lineTo(x + (w * 0.19 * dir), h * 0.50)
        ..quadraticBezierTo(x + (w * 0.29 * dir), h * 0.44, x + (w * 0.30 * dir), h * 0.61)
        ..lineTo(x + (w * 0.22 * dir), h * 0.70)
        ..quadraticBezierTo(x + (w * 0.14 * dir), h * 0.79, x + (w * 0.04 * dir), h * 0.77)
        ..quadraticBezierTo(x - (w * 0.02 * dir), h * 0.75, x, h * 0.66)
        ..close();
    }

    final leftHand = handPath(x: w * 0.21, mirrored: false);
    final rightHand = handPath(x: w * 0.79, mirrored: true);

    final skinPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF7D5B8), Color(0xFFDEAA84), Color(0xFFA35D35)],
      ).createShader(Rect.fromLTWH(w * 0.03, h * 0.45, w * 0.94, h * 0.36));
    final palmShadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF6D3F26).withValues(alpha: 0.58);
    final fingerCrease = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7B4528).withValues(alpha: 0.62);

    canvas.drawPath(leftHand, skinPaint);
    canvas.drawPath(rightHand, skinPaint);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.27, h * 0.63)
        ..quadraticBezierTo(w * 0.31, h * 0.58, w * 0.36, h * 0.62),
      palmShadow,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.73, h * 0.63)
        ..quadraticBezierTo(w * 0.69, h * 0.58, w * 0.64, h * 0.62),
      palmShadow,
    );
    for (final y in [0.56, 0.60, 0.64]) {
      canvas.drawLine(Offset(w * 0.31, h * y), Offset(w * 0.39, h * (y + 0.015)), fingerCrease);
      canvas.drawLine(Offset(w * 0.69, h * y), Offset(w * 0.61, h * (y + 0.015)), fingerCrease);
    }
    canvas.drawPath(leftHand, stroke);
    canvas.drawPath(rightHand, stroke);

    final cuffPaint = Paint()..style = PaintingStyle.fill..color = const Color(0xFF1D1F24);
    final cuffStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF6F7784);
    final leftCuff = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.02, h * 0.64, w * 0.16, h * 0.155),
      Radius.circular(w * 0.035),
    );
    final rightCuff = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.82, h * 0.64, w * 0.16, h * 0.155),
      Radius.circular(w * 0.035),
    );
    canvas.drawRRect(leftCuff, cuffPaint);
    canvas.drawRRect(rightCuff, cuffPaint);
    canvas.drawRRect(leftCuff, cuffStroke);
    canvas.drawRRect(rightCuff, cuffStroke);

    for (final x in [0.045, 0.085, 0.125, 0.865, 0.905, 0.945]) {
      canvas.drawCircle(Offset(w * x, h * 0.715), w * 0.009, Paint()..color = const Color(0xFF9FA8B7));
      canvas.drawCircle(
        Offset(w * x, h * 0.715),
        w * 0.009,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = const Color(0xFF2D3440),
      );
    }

    final chainStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFB7BDC8);
    final chainShadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF2D3440).withValues(alpha: 0.55);

    final leftWrist = Offset(w * 0.175, h * 0.745);
    final rightWrist = Offset(w * 0.825, h * 0.745);
    canvas.drawCircle(leftWrist, w * 0.019, Paint()..color = const Color(0xFF9DA6B5));
    canvas.drawCircle(rightWrist, w * 0.019, Paint()..color = const Color(0xFF9DA6B5));

    const chainLinks = 8;
    for (int i = 0; i < chainLinks; i++) {
      final t = i / (chainLinks - 1);
      final cx = leftWrist.dx + (rightWrist.dx - leftWrist.dx) * t;
      final baseCy = leftWrist.dy + (rightWrist.dy - leftWrist.dy) * t;
      final sag = (0.16 - ((t - 0.5).abs() * 0.32)).clamp(0.0, 0.16);
      final cy = baseCy + (h * sag) + swing * (1 - ((t - 0.5).abs() * 1.35));
      final rect = Rect.fromCenter(center: Offset(cx, cy), width: w * 0.075, height: h * 0.06);
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(i.isEven ? 0.45 : -0.45);
      canvas.translate(-cx, -cy);
      canvas.drawOval(rect, chainStroke);
      canvas.drawOval(rect, chainShadow);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ChainedHandsSharePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.strokeColor != strokeColor;
  }
}

class SealedBookmarkPainter extends CustomPainter {
  SealedBookmarkPainter({
    required this.isSaved,
    required this.stamp,
    required this.strokeColor,
  });

  final bool isSaved;
  final double stamp;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final pulse = 1.0 + (math.sin(stamp * math.pi) * 0.08);
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.scale(pulse, 1.0 - ((pulse - 1.0) * 0.38));
    canvas.translate(-w / 2, -h / 2);

    final bookmark = Path()
      ..moveTo(w * 0.18, h * 0.08)
      ..lineTo(w * 0.82, h * 0.08)
      ..quadraticBezierTo(w * 0.88, h * 0.08, w * 0.88, h * 0.15)
      ..lineTo(w * 0.88, h * 0.88)
      ..lineTo(w * 0.50, h * 0.71)
      ..lineTo(w * 0.12, h * 0.88)
      ..lineTo(w * 0.12, h * 0.15)
      ..quadraticBezierTo(w * 0.12, h * 0.08, w * 0.18, h * 0.08)
      ..close();

    canvas.drawPath(
      bookmark,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isSaved
              ? const [Color(0xFF9F0018), Color(0xFF62000F), Color(0xFF280008)]
              : const [Color(0xFF2A2A2E), Color(0xFF1D1E22), Color(0xFF121317)],
        ).createShader(Rect.fromLTWH(w * 0.10, h * 0.08, w * 0.80, h * 0.82)),
    );

    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = isSaved
          ? const Color(0xFFEE8897).withValues(alpha: 0.65)
          : const Color(0xFF7B7F87).withValues(alpha: 0.58);
    canvas.drawLine(Offset(w * 0.22, h * 0.18), Offset(w * 0.22, h * 0.78), stitch);
    canvas.drawLine(Offset(w * 0.78, h * 0.18), Offset(w * 0.78, h * 0.78), stitch);

    if (!isSaved) {
      final crack = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = Colors.black.withValues(alpha: 0.36);
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.32, h * 0.39)
          ..lineTo(w * 0.44, h * 0.46)
          ..lineTo(w * 0.36, h * 0.57),
        crack,
      );
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.67, h * 0.34)
          ..lineTo(w * 0.57, h * 0.45)
          ..lineTo(w * 0.65, h * 0.52),
        crack,
      );
    }

    final ringCenter = Offset(w * 0.50, h * 0.42);
    canvas.drawCircle(
      ringCenter,
      w * 0.13,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC7CED8), Color(0xFF8E97A5), Color(0xFF4E5663)],
        ).createShader(Rect.fromCircle(center: ringCenter, radius: w * 0.13)),
    );
    canvas.drawCircle(
      ringCenter,
      w * 0.077,
      Paint()
        ..style = PaintingStyle.fill
        ..color = isSaved ? const Color(0xFFA10019) : const Color(0xFF22242A),
    );

    if (isSaved) {
      canvas.drawArc(
        Rect.fromCircle(center: ringCenter, radius: w * 0.072),
        -0.5,
        4.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFFF5E79).withValues(alpha: 0.92),
      );
    }

    canvas.drawPath(
      bookmark,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = strokeColor.withValues(alpha: 0.9),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SealedBookmarkPainter oldDelegate) {
    return oldDelegate.isSaved != isSaved ||
        oldDelegate.stamp != stamp ||
        oldDelegate.strokeColor != strokeColor;
  }
}
