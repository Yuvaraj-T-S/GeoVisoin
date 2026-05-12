import 'package:flutter/material.dart';
import '../core/design_system.dart';

// ────────────────────────────────────────────────────────────────────────────
// ENROLLMENT BOUNDING BOX OVERLAY PAINTER
// Draws a rounded-corner targeting frame with pulsing corner accents
// ────────────────────────────────────────────────────────────────────────────
class FaceBoxPainter extends CustomPainter {
  final bool faceDetected;
  final double pulse; // 0.0 → 1.0 from AnimationController

  FaceBoxPainter({required this.faceDetected, required this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final color = faceDetected ? DS.accent : DS.textMuted;
    final glowOpacity = faceDetected ? (0.3 + pulse * 0.3) : 0.1;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    // Calculate the face-guide box (centred, 60% width)
    final boxW = size.width  * 0.6;
    final boxH = boxW * 1.3;
    final left  = (size.width  - boxW) / 2;
    final top   = (size.height - boxH) / 2;
    final rect  = Rect.fromLTWH(left, top, boxW, boxH);
    final rr    = RRect.fromRectAndRadius(rect, const Radius.circular(20));

    // Glow shadow when face detected
    if (faceDetected) {
      final glowPaint = Paint()
        ..color = DS.accent.withOpacity(glowOpacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 + pulse * 8);
      canvas.drawRRect(rr, glowPaint);
    }

    // Corner accent brackets (L-shaped)
    const cornerLen = 28.0;
    const r = 8.0;

    void drawCorner(Offset p, double dx, double dy) {
      final path = Path()
        ..moveTo(p.dx + dx * cornerLen, p.dy)
        ..lineTo(p.dx + dx * r, p.dy)
        ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + dy * r)
        ..lineTo(p.dx, p.dy + dy * cornerLen);
      canvas.drawPath(path, paint);
    }

    drawCorner(Offset(left, top),        1,  1);
    drawCorner(Offset(left + boxW, top), -1,  1);
    drawCorner(Offset(left, top + boxH),  1, -1);
    drawCorner(Offset(left + boxW, top + boxH), -1, -1);

    // Centre crosshair dot
    if (faceDetected) {
      canvas.drawCircle(
        rect.center,
        3 + pulse * 2,
        Paint()..color = color.withOpacity(0.8),
      );
    }
  }

  @override
  bool shouldRepaint(FaceBoxPainter old) =>
      old.faceDetected != faceDetected || old.pulse != pulse;
}

// ────────────────────────────────────────────────────────────────────────────
// VERIFICATION SCAN LINE PAINTER
// Draws a sweeping horizontal line + pulsing border ring
// ────────────────────────────────────────────────────────────────────────────
class ScanLinePainter extends CustomPainter {
  final double scanProgress; // 0.0 → 1.0 (vertical position)
  final double ringPulse;    // 0.0 → 1.0 (ring glow intensity)
  final bool   isMatch;
  final bool   isNoMatch;

  ScanLinePainter({
    required this.scanProgress,
    required this.ringPulse,
    this.isMatch   = false,
    this.isNoMatch = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    Color ringColor;
    if (isMatch) {
      ringColor = DS.success;
    } else if (isNoMatch) ringColor = DS.danger;
    else                ringColor = DS.accent;

    final glowOpacity = 0.25 + ringPulse * 0.4;

    // ── Outer pulsing ring ──────────────────────────────────────────────
    final ringRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(ringRect, const Radius.circular(DS.rLg));

    final ringGlow = Paint()
      ..color = ringColor.withOpacity(glowOpacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 + ringPulse * 12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawRRect(rrect, ringGlow);

    final ringBorder = Paint()
      ..color = ringColor.withOpacity(0.6 + ringPulse * 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRRect(rrect, ringBorder);

    // ── Sweeping scan line ──────────────────────────────────────────────
    final scanY = size.height * scanProgress;

    final gradShader = LinearGradient(
      colors: [
        Colors.transparent,
        DS.accent.withOpacity(0.05),
        DS.accent.withOpacity(0.8),
        DS.accent.withOpacity(0.05),
        Colors.transparent,
      ],
      stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
    ).createShader(Rect.fromLTWH(0, scanY - 2, size.width, 4));

    final linePaint = Paint()
      ..shader = gradShader
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(0, scanY), Offset(size.width, scanY), linePaint);

    // Glow trail below the line
    final trailGrad = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [DS.accent.withOpacity(0.15), Colors.transparent],
    ).createShader(Rect.fromLTWH(0, scanY - 40, size.width, 40));

    canvas.drawRect(
      Rect.fromLTWH(0, scanY - 40, size.width, 40),
      Paint()..shader = trailGrad,
    );
  }

  @override
  bool shouldRepaint(ScanLinePainter old) =>
      old.scanProgress != scanProgress ||
      old.ringPulse    != ringPulse    ||
      old.isMatch      != isMatch      ||
      old.isNoMatch    != isNoMatch;
}

// ────────────────────────────────────────────────────────────────────────────
// SHIMMER PROGRESS PAINTER
// Draws a gradient progress bar with an animated shimmer highlight
// ────────────────────────────────────────────────────────────────────────────
class ShimmerProgressPainter extends CustomPainter {
  final double progress;  // 0.0 → 1.0
  final double shimmer;   // 0.0 → 1.0 (shimmer position)

  ShimmerProgressPainter({required this.progress, required this.shimmer});

  @override
  void paint(Canvas canvas, Size size) {
    final rr = Radius.circular(size.height / 2);

    // Track
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        rr,
      ),
      Paint()..color = DS.bgGlass,
    );

    if (progress <= 0) return;

    final fillW = size.width * progress;

    // Gradient fill
    final fillShader = const LinearGradient(
      colors: [DS.accent, DS.accentLight],
    ).createShader(Rect.fromLTWH(0, 0, fillW, size.height));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, fillW, size.height),
        rr,
      ),
      Paint()..shader = fillShader,
    );

    // Shimmer highlight
    final shimX = fillW * shimmer - fillW * 0.3;
    final shimmerShader = LinearGradient(
      colors: [
        Colors.transparent,
        Colors.white.withOpacity(0.35),
        Colors.transparent,
      ],
    ).createShader(Rect.fromLTWH(shimX, 0, fillW * 0.3, size.height));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, fillW, size.height),
        rr,
      ),
      Paint()..shader = shimmerShader,
    );
  }

  @override
  bool shouldRepaint(ShimmerProgressPainter old) =>
      old.progress != progress || old.shimmer != shimmer;
}
