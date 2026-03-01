import 'package:flutter/material.dart';
import 'package:insta_project/l10n/app_strings.dart';
import 'dart:math' as math;

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.activityUnreadCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Activity okunmamış bildirim sayısı.
  final int activityUnreadCount;

  @override
  Widget build(BuildContext context) {
    final navTheme = Theme.of(context).bottomNavigationBarTheme;
    final activeColor =
        navTheme.selectedItemColor ?? Theme.of(context).colorScheme.onSurface;
    final inactiveColor =
        navTheme.unselectedItemColor ??
        Theme.of(context).iconTheme.color?.withValues(alpha: 0.72) ??
        Colors.grey;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.55),
            width: 0.8,
          ),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        items: [
          BottomNavigationBarItem(
            icon: _BurningHomeNavIcon(color: inactiveColor, isLit: false),
            activeIcon: _BurningHomeNavIcon(color: activeColor, isLit: true),
            label: context.tr('home'),
          ),
          BottomNavigationBarItem(
            icon: _PredatorEyeNavIcon(color: inactiveColor, animate: false),
            activeIcon: _PredatorEyeNavIcon(color: activeColor, animate: true),
            label: context.tr('search'),
          ),
          BottomNavigationBarItem(
            icon: _StaticHourglassNavIcon(
              color: inactiveColor,
              isActive: false,
            ),
            activeIcon: _StaticHourglassNavIcon(
              color: activeColor,
              isActive: true,
            ),
            label: 'Reels',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible: activityUnreadCount > 0,
              label: Text(
                activityUnreadCount > 99 ? '99+' : '$activityUnreadCount',
                style: const TextStyle(fontSize: 10),
              ),
              child: _CrackedBellNavIcon(color: inactiveColor, isActive: false),
            ),
            activeIcon: Badge(
              isLabelVisible: activityUnreadCount > 0,
              label: Text(
                activityUnreadCount > 99 ? '99+' : '$activityUnreadCount',
                style: const TextStyle(fontSize: 10),
              ),
              child: _CrackedBellNavIcon(
                color: const Color(0xFFD81B3A),
                isActive: true,
              ),
            ),
            label: context.tr('activity'),
          ),
          BottomNavigationBarItem(
            icon: _ClownMaskNavIcon(color: inactiveColor, isActive: false),
            activeIcon: _ClownMaskNavIcon(color: activeColor, isActive: true),
            label: context.tr('profile'),
          ),
        ],
      ),
    );
  }
}

class _StaticHourglassNavIcon extends StatelessWidget {
  const _StaticHourglassNavIcon({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: _StaticHourglassPainter(color: color, isActive: isActive),
      ),
    );
  }
}

class _StaticHourglassPainter extends CustomPainter {
  const _StaticHourglassPainter({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    final glassFill = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: 0.08);

    // Caps only
    canvas.drawLine(
      Offset(w * 0.22, h * 0.10),
      Offset(w * 0.78, h * 0.10),
      outline,
    );
    canvas.drawLine(
      Offset(w * 0.22, h * 0.90),
      Offset(w * 0.78, h * 0.90),
      outline,
    );

    final glass = Path()
      ..moveTo(w * 0.28, h * 0.14)
      ..quadraticBezierTo(w * 0.34, h * 0.38, w * 0.50, h * 0.50)
      ..quadraticBezierTo(w * 0.66, h * 0.38, w * 0.72, h * 0.14)
      ..lineTo(w * 0.62, h * 0.14)
      ..quadraticBezierTo(w * 0.58, h * 0.33, w * 0.50, h * 0.50)
      ..quadraticBezierTo(w * 0.42, h * 0.33, w * 0.38, h * 0.14)
      ..close()
      ..moveTo(w * 0.28, h * 0.86)
      ..quadraticBezierTo(w * 0.34, h * 0.62, w * 0.50, h * 0.50)
      ..quadraticBezierTo(w * 0.66, h * 0.62, w * 0.72, h * 0.86)
      ..lineTo(w * 0.62, h * 0.86)
      ..quadraticBezierTo(w * 0.58, h * 0.67, w * 0.50, h * 0.50)
      ..quadraticBezierTo(w * 0.42, h * 0.67, w * 0.38, h * 0.86)
      ..close();

    canvas.drawPath(glass, glassFill);
    canvas.drawPath(glass, outline);

    final sandPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = isActive
          ? const Color(0xFFD81B3A)
          : color.withValues(alpha: 0.55);

    final topSand = Path()
      ..moveTo(w * 0.34, h * 0.25)
      ..lineTo(w * 0.66, h * 0.25)
      ..lineTo(w * 0.54, h * 0.48)
      ..lineTo(w * 0.46, h * 0.48)
      ..close();
    canvas.drawPath(topSand, sandPaint);

    // Static stream in the middle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.56),
          width: w * 0.020,
          height: h * 0.22,
        ),
        Radius.circular(w * 0.01),
      ),
      sandPaint,
    );

    final bottomSand = Path()
      ..moveTo(w * 0.34, h * 0.84)
      ..lineTo(w * 0.66, h * 0.84)
      ..lineTo(w * 0.58, h * 0.66)
      ..lineTo(w * 0.42, h * 0.66)
      ..close();
    canvas.drawPath(bottomSand, sandPaint);
  }

  @override
  bool shouldRepaint(covariant _StaticHourglassPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isActive != isActive;
  }
}

class _BurningHomeNavIcon extends StatelessWidget {
  const _BurningHomeNavIcon({required this.color, required this.isLit});

  final Color color;
  final bool isLit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: _BurningHomePainter(color: color, isLit: isLit),
      ),
    );
  }
}

class _BurningHomePainter extends CustomPainter {
  const _BurningHomePainter({required this.color, required this.isLit});

  final Color color;
  final bool isLit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    final body = Path()
      ..moveTo(w * 0.22, h * 0.84)
      ..lineTo(w * 0.22, h * 0.44)
      ..lineTo(w * 0.78, h * 0.44)
      ..lineTo(w * 0.78, h * 0.84)
      ..lineTo(w * 0.60, h * 0.84)
      ..lineTo(w * 0.58, h * 0.71)
      ..lineTo(w * 0.42, h * 0.71)
      ..lineTo(w * 0.40, h * 0.84)
      ..close();

    final roof = Path()
      ..moveTo(w * 0.14, h * 0.46)
      ..lineTo(w * 0.32, h * 0.29)
      ..lineTo(w * 0.40, h * 0.37)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.60, h * 0.37)
      ..lineTo(w * 0.68, h * 0.29)
      ..lineTo(w * 0.86, h * 0.46)
      ..lineTo(w * 0.14, h * 0.46);

    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isLit
              ? const [Color(0xFF1A1A1A), Color(0xFF0D0D0D)]
              : const [Color(0xFF1E1E1E), Color(0xFF111111)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(body, outline);
    canvas.drawPath(roof, outline);

    // Side windows (eye-like)
    final leftEye = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.28, h * 0.53, w * 0.11, h * 0.09),
      Radius.circular(w * 0.04),
    );
    final rightEye = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.61, h * 0.53, w * 0.11, h * 0.09),
      Radius.circular(w * 0.04),
    );

    final door = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.43, h * 0.56, w * 0.14, h * 0.23),
      Radius.circular(w * 0.03),
    );

    if (isLit) {
      final ember = Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF5A3B), Color(0xFFD81B3A)],
        ).createShader(Rect.fromLTWH(0, 0, w, h));

      canvas.drawRRect(leftEye, ember);
      canvas.drawRRect(rightEye, ember);

      canvas.drawRRect(door, ember);

      final flame = Path()
        ..moveTo(w * 0.50, h * 0.63)
        ..quadraticBezierTo(w * 0.56, h * 0.58, w * 0.54, h * 0.69)
        ..quadraticBezierTo(w * 0.50, h * 0.75, w * 0.46, h * 0.69)
        ..quadraticBezierTo(w * 0.44, h * 0.64, w * 0.50, h * 0.63)
        ..close();
      canvas.drawPath(
        flame,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFFFFC04A),
      );

      canvas.drawCircle(
        Offset(w * 0.50, h * 0.62),
        w * 0.18,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0x44D81B3A),
      );
    } else {
      final dimFill = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.12);
      canvas.drawRRect(leftEye, dimFill);
      canvas.drawRRect(rightEye, dimFill);
      canvas.drawRRect(door, dimFill);
    }

    // Cracks for sinister style
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.9);
    canvas.drawLine(
      Offset(w * 0.32, h * 0.46),
      Offset(w * 0.29, h * 0.54),
      crack,
    );
    canvas.drawLine(
      Offset(w * 0.29, h * 0.54),
      Offset(w * 0.33, h * 0.58),
      crack,
    );
    canvas.drawLine(
      Offset(w * 0.68, h * 0.46),
      Offset(w * 0.71, h * 0.54),
      crack,
    );
    canvas.drawLine(
      Offset(w * 0.71, h * 0.54),
      Offset(w * 0.67, h * 0.58),
      crack,
    );

    canvas.drawRRect(leftEye, outline);
    canvas.drawRRect(rightEye, outline);
    canvas.drawRRect(door, outline);
  }

  @override
  bool shouldRepaint(covariant _BurningHomePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isLit != isLit;
  }
}

class _PredatorEyeNavIcon extends StatefulWidget {
  const _PredatorEyeNavIcon({required this.color, required this.animate});

  final Color color;
  final bool animate;

  @override
  State<_PredatorEyeNavIcon> createState() => _PredatorEyeNavIconState();
}

class _PredatorEyeNavIconState extends State<_PredatorEyeNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _blinkController;

  @override
  void initState() {
    super.initState();
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _blinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) {
      return SizedBox(
        width: 26,
        height: 26,
        child: CustomPaint(
          painter: _PredatorEyePainter(color: widget.color, phase: 0.12),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _blinkController,
      builder: (context, _) {
        return SizedBox(
          width: 26,
          height: 26,
          child: CustomPaint(
            painter: _PredatorEyePainter(
              color: widget.color,
              phase: _blinkController.value,
            ),
          ),
        );
      },
    );
  }
}

class _PredatorEyePainter extends CustomPainter {
  const _PredatorEyePainter({required this.color, required this.phase});

  final Color color;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.5);

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    final sclera = Path()
      ..moveTo(w * 0.12, h * 0.50)
      ..quadraticBezierTo(w * 0.28, h * 0.24, w * 0.50, h * 0.24)
      ..quadraticBezierTo(w * 0.72, h * 0.24, w * 0.88, h * 0.50)
      ..quadraticBezierTo(w * 0.72, h * 0.76, w * 0.50, h * 0.76)
      ..quadraticBezierTo(w * 0.28, h * 0.76, w * 0.12, h * 0.50)
      ..close();
    canvas.drawPath(
      sclera,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.08),
    );
    canvas.drawPath(sclera, outline);

    final irisCenter = Offset(
      center.dx + (w * 0.02 * math.sin(phase * math.pi * 2)),
      center.dy + (h * 0.008 * math.cos(phase * math.pi * 2)),
    );
    canvas.drawCircle(
      irisCenter,
      w * 0.18,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFD81B3A),
    );
    canvas.drawCircle(
      irisCenter,
      w * 0.12,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF0D0D0D),
    );

    final slit = RRect.fromRectAndRadius(
      Rect.fromCenter(center: irisCenter, width: w * 0.045, height: h * 0.34),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(
      slit,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF080808),
    );

    final upperLid = Path()
      ..moveTo(w * 0.14, h * 0.46)
      ..quadraticBezierTo(w * 0.50, h * 0.18, w * 0.86, h * 0.46)
      ..lineTo(w * 0.86, h * 0.34)
      ..quadraticBezierTo(w * 0.50, h * 0.09, w * 0.14, h * 0.34)
      ..close();
    canvas.drawPath(
      upperLid,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0x22000000),
    );

    canvas.drawCircle(
      Offset(w * 0.56, h * 0.43),
      w * 0.03,
      Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _PredatorEyePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.phase != phase;
  }
}

class _CrackedBellNavIcon extends StatelessWidget {
  const _CrackedBellNavIcon({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: _CrackedBellPainter(color: color, isActive: isActive),
      ),
    );
  }
}

class _CrackedBellPainter extends CustomPainter {
  const _CrackedBellPainter({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outlineColor = isActive ? const Color(0xFF111111) : color;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = outlineColor;

    final bell = Path()
      ..moveTo(w * 0.20, h * 0.72)
      ..quadraticBezierTo(w * 0.22, h * 0.46, w * 0.34, h * 0.32)
      ..quadraticBezierTo(w * 0.42, h * 0.24, w * 0.50, h * 0.24)
      ..quadraticBezierTo(w * 0.58, h * 0.24, w * 0.66, h * 0.32)
      ..quadraticBezierTo(w * 0.78, h * 0.46, w * 0.80, h * 0.72)
      ..lineTo(w * 0.20, h * 0.72)
      ..close();

    canvas.drawPath(
      bell,
      Paint()
        ..style = PaintingStyle.fill
        ..shader =
            (isActive
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFD81B3A), Color(0xFFD81B3A)],
                      )
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          color.withValues(alpha: 0.10),
                          color.withValues(alpha: 0.05),
                        ],
                      ))
                .createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(bell, outline);

    // Bell base
    canvas.drawLine(
      Offset(w * 0.26, h * 0.72),
      Offset(w * 0.74, h * 0.72),
      outline,
    );

    // Clapper
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.79),
      w * 0.06,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color,
    );

    // Cracks
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = outlineColor.withValues(alpha: 0.95);
    canvas.drawLine(
      Offset(w * 0.40, h * 0.39),
      Offset(w * 0.45, h * 0.50),
      crack,
    );
    canvas.drawLine(
      Offset(w * 0.45, h * 0.50),
      Offset(w * 0.40, h * 0.58),
      crack,
    );
    canvas.drawLine(
      Offset(w * 0.62, h * 0.44),
      Offset(w * 0.58, h * 0.52),
      crack,
    );

    // Top handle
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.24),
        width: w * 0.20,
        height: h * 0.14,
      ),
      math.pi,
      math.pi,
      false,
      outline,
    );

    // Active deep red glow
    if (isActive) {
      canvas.drawCircle(
        Offset(w * 0.50, h * 0.56),
        w * 0.18,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0x33D81B3A),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrackedBellPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.isActive != isActive;
  }
}

class _ClownMaskNavIcon extends StatefulWidget {
  const _ClownMaskNavIcon({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  State<_ClownMaskNavIcon> createState() => _ClownMaskNavIconState();
}

class _ClownMaskNavIconState extends State<_ClownMaskNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flowController;

  @override
  void initState() {
    super.initState();
    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    )..repeat();
  }

  @override
  void dispose() {
    _flowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) {
      return SizedBox(
        width: 24,
        height: 24,
        child: CustomPaint(
          painter: _ClownMaskPainter(
            color: widget.color,
            isActive: false,
            phase: 0,
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _flowController,
      builder: (context, _) {
        return SizedBox(
          width: 24,
          height: 24,
          child: CustomPaint(
            painter: _ClownMaskPainter(
              color: widget.color,
              isActive: true,
              phase: _flowController.value,
            ),
          ),
        );
      },
    );
  }
}

class _ClownMaskPainter extends CustomPainter {
  const _ClownMaskPainter({
    required this.color,
    required this.isActive,
    required this.phase,
  });

  final Color color;
  final bool isActive;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    final mask = Path()
      ..moveTo(w * 0.20, h * 0.34)
      ..quadraticBezierTo(w * 0.30, h * 0.16, w * 0.50, h * 0.16)
      ..quadraticBezierTo(w * 0.70, h * 0.16, w * 0.80, h * 0.34)
      ..quadraticBezierTo(w * 0.82, h * 0.56, w * 0.72, h * 0.76)
      ..quadraticBezierTo(w * 0.60, h * 0.88, w * 0.50, h * 0.90)
      ..quadraticBezierTo(w * 0.40, h * 0.88, w * 0.28, h * 0.76)
      ..quadraticBezierTo(w * 0.18, h * 0.56, w * 0.20, h * 0.34)
      ..close();

    final fill = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isActive
            ? const [Color(0xFFEEEFF3), Color(0xFFC8CBD1)]
            : [color.withValues(alpha: 0.12), color.withValues(alpha: 0.06)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(mask, fill);
    canvas.drawPath(mask, outline);

    // Brow wrinkles
    final wrinkle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color.withValues(alpha: 0.85);
    canvas.drawArc(
      Rect.fromLTWH(w * 0.28, h * 0.28, w * 0.18, h * 0.10),
      math.pi * 0.95,
      math.pi * 0.55,
      false,
      wrinkle,
    );
    canvas.drawArc(
      Rect.fromLTWH(w * 0.54, h * 0.28, w * 0.18, h * 0.10),
      -math.pi * 0.50,
      math.pi * 0.55,
      false,
      wrinkle,
    );

    // Eyes
    final eyeLeft = Rect.fromCenter(
      center: Offset(w * 0.38, h * 0.44),
      width: w * 0.14,
      height: h * 0.10,
    );
    final eyeRight = Rect.fromCenter(
      center: Offset(w * 0.62, h * 0.44),
      width: w * 0.14,
      height: h * 0.10,
    );
    canvas.drawOval(
      eyeLeft,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF0D0D0D),
    );
    canvas.drawOval(
      eyeRight,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF0D0D0D),
    );

    // Nose
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.54),
      w * 0.055,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFD81B3A),
    );

    // Scary smile
    final smile = Path()
      ..moveTo(w * 0.34, h * 0.68)
      ..quadraticBezierTo(w * 0.50, h * 0.76, w * 0.66, h * 0.68)
      ..quadraticBezierTo(w * 0.50, h * 0.83, w * 0.34, h * 0.68)
      ..close();
    canvas.drawPath(
      smile,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF111111),
    );
    canvas.drawPath(smile, outline);

    // Teeth
    final tooth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFFDDE1E7);
    canvas.drawLine(
      Offset(w * 0.40, h * 0.69),
      Offset(w * 0.40, h * 0.73),
      tooth,
    );
    canvas.drawLine(
      Offset(w * 0.50, h * 0.70),
      Offset(w * 0.50, h * 0.74),
      tooth,
    );
    canvas.drawLine(
      Offset(w * 0.60, h * 0.69),
      Offset(w * 0.60, h * 0.73),
      tooth,
    );

    if (isActive) {
      final t = phase;
      final leftLen =
          h * (0.05 + 0.10 * (0.5 + 0.5 * math.sin((t * 2 * math.pi))));
      final rightLen =
          h * (0.05 + 0.10 * (0.5 + 0.5 * math.sin((t * 2 * math.pi) + 1.5)));
      final blood = Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFD81B3A);

      // Tears from eyes
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.355, h * 0.48, w * 0.045, leftLen),
          Radius.circular(w * 0.02),
        ),
        blood,
      );
      canvas.drawCircle(
        Offset(w * 0.378, h * (0.48 + leftLen)),
        w * 0.016,
        blood,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.598, h * 0.48, w * 0.045, rightLen),
          Radius.circular(w * 0.02),
        ),
        blood,
      );
      canvas.drawCircle(
        Offset(w * 0.621, h * (0.48 + rightLen)),
        w * 0.016,
        blood,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ClownMaskPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.isActive != isActive ||
        oldDelegate.phase != phase;
  }
}
