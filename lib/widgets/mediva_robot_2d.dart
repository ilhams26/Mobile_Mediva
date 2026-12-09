import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Aset 2D Robot Mediva AI yang terinspirasi dari maskot Robot Mediva di Web,
/// dipadukan dengan motion graphic interaktif 60fps yang bereaksi secara real-time
/// terhadap pergeseran slide onboarding ([pageOffset]).
class MedivaRobot2D extends StatelessWidget {
  const MedivaRobot2D({
    super.key,
    required this.pageOffset,
    required this.animationValue,
    this.size = 300,
    this.reducedMotion = false,
  });

  /// Nilai kontinu dari PageController (0.0 .. 2.0).
  final double pageOffset;

  /// Nilai animasi ambient loop (0.0 .. 1.0).
  final double animationValue;

  /// Ukuran kotak kanvas logis widget.
  final double size;

  /// Menghormati pengaturan aksesibilitas reduced-motion sistem.
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Ilustrasi animasi Robot Asisten Mediva AI',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _MedivaRobot2DPainter(
            pageOffset: pageOffset.clamp(0.0, 2.0),
            time: reducedMotion ? 0.0 : animationValue * math.pi * 2,
            isDark: isDark,
            reducedMotion: reducedMotion,
          ),
        ),
      ),
    );
  }
}

class _MedivaRobot2DPainter extends CustomPainter {
  _MedivaRobot2DPainter({
    required this.pageOffset,
    required this.time,
    required this.isDark,
    required this.reducedMotion,
  });

  final double pageOffset;
  final double time;
  final bool isDark;
  final bool reducedMotion;

  // Palet warna resmi Robot Mediva (sinkron dengan Web & AppColors)
  static const Color _primaryBlue = Color(0xFF1565C0);
  static const Color _primaryLight = Color(0xFF1976D2);
  static const Color _skyBlue = Color(0xFF42A5F5);
  static const Color _cyanGlow = Color(0xFF4DD0FF);
  static const Color _visorDark = Color(0xFF0A2350);
  static const Color _visorDeep = Color(0xFF05132E);
  static const Color _ceramicTop = Color(0xFFFFFFFF);
  static const Color _ceramicMid = Color(0xFFE8F1FC);
  static const Color _ceramicShade = Color(0xFFC5DCF7);
  static const Color _greenBeacon = Color(0xFF4CAF50);
  static const Color _greenSoft = Color(0xFF66BB6A);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 320.0;
    canvas.save();
    canvas.translate(
      (size.width - 320.0 * scale) / 2,
      (size.height - 320.0 * scale) / 2,
    );
    canvas.scale(scale);

    // Bobot kehadiran tiap slide (0.0 .. 1.0) untuk transisi morphing halus
    final double w0 = (1.0 - pageOffset).clamp(0.0, 1.0);
    final double w1 = (1.0 - (pageOffset - 1.0).abs()).clamp(0.0, 1.0);
    final double w2 = (pageOffset - 1.0).clamp(0.0, 1.0);

    // Kecepatan/arah drag relatif terhadap halaman terdekat untuk efek lean kinetik
    final double nearest = pageOffset.roundToDouble();
    final double dragDelta = (pageOffset - nearest).clamp(-0.5, 0.5);

    // Gerakan melayang lembut (hover)
    final double hoverY = reducedMotion ? 0.0 : math.sin(time * 2.0) * 6.5;
    final double breathScale =
        reducedMotion ? 1.0 : 1.0 + math.sin(time * 2.0) * 0.015;

    // 1. Ambient soft glow & radar pulse 2D di belakang robot
    _drawAmbientBackdrop(canvas, w0, w1, w2);

    // 2. Bagian belakang cincin orbit 2D (berputar & miring saat slide digeser)
    _drawOrbitalRings(canvas, hoverY, isBack: true);

    // 3. Bayangan melayang lembut di bawah robot
    _drawGroundShadow(canvas, hoverY);

    // 4. Karakter 2D Robot Mediva AI
    canvas.save();
    canvas.translate(160.0 + dragDelta * -14.0, 168.0 + hoverY);
    canvas.rotate(dragDelta * 0.09);

    _drawTorsoAndNeck(canvas, breathScale);
    _drawArms(canvas, w0, w1, w2);
    _drawHead(canvas, w0, w1, w2, dragDelta);

    canvas.restore();

    // 5. Bagian depan cincin orbit & titik data yang melintas
    _drawOrbitalRings(canvas, hoverY, isBack: false);

    // 6. Elemen motion graphic 2D kontekstual per slide (morph & parallax)
    if (w0 > 0.02) {
      _drawSlide0MotionElements(canvas, w0, pageOffset);
    }
    if (w1 > 0.02) {
      _drawSlide1MotionElements(canvas, w1, pageOffset - 1.0);
    }
    if (w2 > 0.02) {
      _drawSlide2MotionElements(canvas, w2, pageOffset - 2.0);
    }

    // 7. Partikel bintang 4-sudut lembut (micro-sparkles)
    _drawMicroSparkles(canvas);

    canvas.restore();
  }

  void _drawAmbientBackdrop(Canvas canvas, double w0, double w1, double w2) {
    final Color accentColor = Color.lerp(
          Color.lerp(_primaryLight, const Color(0xFF00ACC1), w1)!,
          _greenBeacon,
          w2 * 0.45,
        ) ??
        _primaryLight;

    // Aura radial lembut di belakang robot
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: isDark ? 0.24 : 0.16),
          _cyanGlow.withValues(alpha: isDark ? 0.10 : 0.08),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(const Rect.fromLTWH(20, 20, 280, 280));
    canvas.drawCircle(const Offset(160, 160), 132, haloPaint);

    // Lingkaran sonar/pulse tipis yang mengembang halus
    final double pulse = reducedMotion ? 0.35 : (time / (math.pi * 2)) % 1.0;
    final double pulseRadius = 78.0 + pulse * 58.0;
    final double pulseAlpha = (1.0 - pulse) * (isDark ? 0.22 : 0.18);
    final pulsePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _skyBlue.withValues(alpha: pulseAlpha);
    canvas.drawCircle(const Offset(160, 154), pulseRadius, pulsePaint);

    // Cincin geometris tipis statis/berputar perlahan sebagai frame 2D modern
    final dashedBase = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _primaryLight.withValues(alpha: isDark ? 0.18 : 0.12);
    canvas.drawCircle(const Offset(160, 154), 108, dashedBase);
  }

  void _drawOrbitalRings(Canvas canvas, double hoverY, {required bool isBack}) {
    canvas.save();
    canvas.translate(160, 148 + hoverY * 0.55);

    // Kemiringan & rotasi orbit ikut bereaksi saat swipe slide!
    final double tilt1 = -0.26 + pageOffset * 0.28;
    final double tilt2 = 0.32 - pageOffset * 0.22;

    _drawSingleOrbit(
      canvas: canvas,
      rx: 112,
      ry: 34,
      tilt: tilt1,
      strokeWidth: 2.4,
      color: _primaryLight.withValues(alpha: isDark ? 0.50 : 0.36),
      dotAngle: time * 1.0 + pageOffset * 2.2,
      dotColor: _cyanGlow,
      isBack: isBack,
    );

    _drawSingleOrbit(
      canvas: canvas,
      rx: 126,
      ry: 40,
      tilt: tilt2,
      strokeWidth: 1.5,
      color: _skyBlue.withValues(alpha: isDark ? 0.38 : 0.26),
      dotAngle: -time * 1.0 + 1.8 - pageOffset * 1.8,
      dotColor: _greenBeacon,
      isBack: isBack,
    );

    canvas.restore();
  }

  void _drawSingleOrbit({
    required Canvas canvas,
    required double rx,
    required double ry,
    required double tilt,
    required double strokeWidth,
    required Color color,
    required double dotAngle,
    required Color dotColor,
    required bool isBack,
  }) {
    canvas.save();
    canvas.rotate(tilt);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;

    // Back arc = bagian atas elips (pi .. 2*pi), Front arc = bagian bawah (0 .. pi)
    final double startAngle = isBack ? math.pi : 0.0;
    canvas.drawArc(rect, startAngle, math.pi, false, ringPaint);

    // Titik cahaya kecil yang mengorbit mengikuti sisi depan/belakang
    final double normAngle = dotAngle % (math.pi * 2);
    final bool dotIsInFront = normAngle >= 0 && normAngle < math.pi;
    if (dotIsInFront == !isBack) {
      final double dx = math.cos(normAngle) * rx;
      final double dy = math.sin(normAngle) * ry;
      final glowPaint = Paint()
        ..color = dotColor.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawCircle(Offset(dx, dy), 6.5, glowPaint);
      canvas.drawCircle(Offset(dx, dy), 3.3, Paint()..color = dotColor);
      canvas.drawCircle(
        Offset(dx - 0.8, dy - 0.8),
        1.2,
        Paint()..color = Colors.white,
      );
    }

    canvas.restore();
  }

  void _drawGroundShadow(Canvas canvas, double hoverY) {
    final double factor = 1.0 - (hoverY / 65.0);
    final shadowPaint = Paint()
      ..color = _primaryBlue.withValues(alpha: isDark ? 0.32 : 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(160, 266),
        width: 96 * factor,
        height: 16 * factor,
      ),
      shadowPaint,
    );
  }

  void _drawTorsoAndNeck(Canvas canvas, double breathScale) {
    // Leher Mediva Blue
    final neckRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-14, -22, 28, 22),
      const Radius.circular(8),
    );
    final neckPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFF0D47A1), _primaryLight, Color(0xFF1565C0)],
      ).createShader(neckRect.outerRect);
    canvas.drawRRect(neckRect, neckPaint);

    // Tubuh glossy ceramic-white
    canvas.save();
    canvas.scale(1.0, breathScale);

    final torsoPath = Path()
      ..moveTo(-42, 6)
      ..cubicTo(-46, 36, -34, 72, 0, 74)
      ..cubicTo(34, 72, 46, 36, 42, 6)
      ..cubicTo(39, -10, 22, -13, 0, -13)
      ..cubicTo(-22, -13, -39, -10, -42, 6)
      ..close();

    final torsoPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.45),
        radius: 1.15,
        colors: [_ceramicTop, _ceramicMid, _ceramicShade],
        stops: [0.0, 0.62, 1.0],
      ).createShader(const Rect.fromLTWH(-46, -14, 92, 90));
    canvas.drawPath(torsoPath, torsoPaint);

    // Outline halus agar tegas di background terang
    canvas.drawPath(
      torsoPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _primaryLight.withValues(alpha: 0.22),
    );

    // Highlight specular lembut di bahu kiri tubuh
    final specularPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      const Rect.fromLTWH(-32, -4, 34, 40),
      math.pi * 0.95,
      math.pi * 0.42,
      false,
      specularPaint,
    );

    // Aksen sabuk bawah biru tipis di perut robot
    final bellyArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = _primaryLight.withValues(alpha: 0.18);
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, 44), width: 58, height: 34),
      0.35,
      math.pi - 0.70,
      false,
      bellyArcPaint,
    );

    // Chest Energy Core Ring (#4DD0FF glowing cyan + medical cross)
    final double corePulse =
        reducedMotion ? 1.0 : 0.85 + 0.15 * math.sin(time * 3.0);
    const coreCenter = Offset(0, 24);
    canvas.drawCircle(
      coreCenter,
      16 * corePulse,
      Paint()
        ..color = _cyanGlow.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(
      coreCenter,
      12.5,
      Paint()..color = _visorDark,
    );
    canvas.drawCircle(
      coreCenter,
      12.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = _cyanGlow,
    );

    // Ikon palang medis (Mediva Plus) menyala di tengah dada
    final crossPaint = Paint()
      ..color = _cyanGlow
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      const Offset(0, 18.5),
      const Offset(0, 29.5),
      crossPaint,
    );
    canvas.drawLine(
      const Offset(-5.5, 24),
      const Offset(5.5, 24),
      crossPaint,
    );

    canvas.restore();
  }

  void _drawArms(Canvas canvas, double w0, double w1, double w2) {
    final double wave = reducedMotion ? 0.0 : math.sin(time * 4.0);
    final double gentleBob = reducedMotion ? 0.0 : math.sin(time * 2.0 + 0.8);

    // Lengan Kiri (pose interpolasi halus antar slide)
    final double leftAngle = (0.35 + gentleBob * 0.06) * w0 +
        (0.45 + gentleBob * 0.04) * w1 +
        (-0.55 + gentleBob * 0.08) * w2;
    _drawSingleArm(
      canvas: canvas,
      shoulder: const Offset(-45, 6),
      angle: leftAngle,
      isRight: false,
    );

    // Lengan Kanan (Slide 0: melambai halo! Slide 1: menunjuk kartu Rx! Slide 2: pose ceria!)
    final double rightAngle = (-1.18 + wave * 0.24) * w0 +
        (-0.62 + gentleBob * 0.06) * w1 +
        (-0.55 - gentleBob * 0.08) * w2;
    _drawSingleArm(
      canvas: canvas,
      shoulder: const Offset(45, 6),
      angle: rightAngle,
      isRight: true,
    );
  }

  void _drawSingleArm({
    required Canvas canvas,
    required Offset shoulder,
    required double angle,
    required bool isRight,
  }) {
    canvas.save();
    canvas.translate(shoulder.dx, shoulder.dy);

    // Sendi bahu putih ceramic
    canvas.drawCircle(
      Offset.zero,
      9.5,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [_ceramicTop, _ceramicShade],
        ).createShader(const Rect.fromLTWH(-10, -10, 20, 20)),
    );

    // Arah rotasi cermin antara lengan kiri & kanan
    canvas.rotate(isRight ? angle : -angle);

    // Batang lengan kapsul ceramic
    final armRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-6.5, 2, 13, 34),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      armRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [_ceramicTop, _ceramicMid, _ceramicShade],
        ).createShader(armRect.outerRect),
    );
    canvas.drawRRect(
      armRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = _primaryLight.withValues(alpha: 0.22),
    );

    // Tangan bulat glossy Mediva Blue (sesuai hands 3D di Web)
    const handCenter = Offset(0, 38);
    canvas.drawCircle(
      handCenter,
      10.5,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [_skyBlue, _primaryLight, _primaryBlue],
        ).createShader(const Rect.fromLTWH(-11, 27, 22, 22)),
    );
    // Highlight tangan
    canvas.drawCircle(
      const Offset(-3.2, 34.5),
      2.6,
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );

    canvas.restore();
  }

  void _drawHead(
    Canvas canvas,
    double w0,
    double w1,
    double w2,
    double dragDelta,
  ) {
    final double headBob = reducedMotion ? 0.0 : math.sin(time * 2.0 - 0.4) * 2.4;
    final double headTilt = dragDelta * 0.18 +
        (reducedMotion ? 0.0 : math.sin(time * 1.0) * 0.035);

    canvas.save();
    canvas.translate(0, -58 + headBob);
    canvas.rotate(headTilt);

    // 1. Antena & Green Pulsing Beacon (#4CAF50 dari Web)
    final double beaconPulse =
        reducedMotion ? 1.0 : 1.0 + math.sin(time * 4.0) * 0.22;
    canvas.drawLine(
      const Offset(0, -40),
      const Offset(0, -61),
      Paint()
        ..color = _ceramicShade
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(-0.8, -41),
      const Offset(-0.8, -60),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Glow hijau antena
    canvas.drawCircle(
      const Offset(0, -65),
      11.5 * beaconPulse,
      Paint()
        ..color = _greenBeacon.withValues(alpha: 0.34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(
      const Offset(0, -65),
      6.2,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [Color(0xFFA5D6A7), _greenSoft, _greenBeacon],
        ).createShader(const Rect.fromLTWH(-7, -72, 14, 14)),
    );
    canvas.drawCircle(
      const Offset(-1.8, -67),
      1.6,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // 2. Ear-Pods Kiri & Kanan (Mediva Blue)
    for (final side in [-1.0, 1.0]) {
      final earRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side * 55, 2), width: 15, height: 30),
        const Radius.circular(7.5),
      );
      canvas.drawRRect(
        earRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_skyBlue, _primaryLight, _primaryBlue],
          ).createShader(earRect.outerRect),
      );
      // Garis LED cyan tipis di ear-pod
      canvas.drawLine(
        Offset(side * 58, -5),
        Offset(side * 58, 9),
        Paint()
          ..color = _cyanGlow.withValues(alpha: 0.85)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Bentuk Kepala Ceramic White
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 106, height: 86),
      const Radius.circular(42),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.55),
          radius: 1.15,
          colors: [_ceramicTop, _ceramicMid, _ceramicShade],
          stops: [0.0, 0.58, 1.0],
        ).createShader(headRect.outerRect),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _primaryLight.withValues(alpha: 0.24),
    );

    // Kilau specular kepala atas
    canvas.drawArc(
      const Rect.fromLTWH(-40, -37, 56, 22),
      math.pi * 1.1,
      math.pi * 0.65,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    // 4. Visor Kaca Gelap Futuristik (#0A2350 -> #05132E)
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 4), width: 82, height: 50),
      const Radius.circular(24),
    );
    canvas.drawRRect(
      visorRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10316B), _visorDark, _visorDeep],
        ).createShader(visorRect.outerRect),
    );
    canvas.drawRRect(
      visorRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = _skyBlue.withValues(alpha: 0.35),
    );

    // Kilau kaca diagonal pada visor
    canvas.save();
    canvas.clipRRect(visorRect);
    final glossPath = Path()
      ..moveTo(-36, -24)
      ..lineTo(-10, -24)
      ..lineTo(-28, 30)
      ..lineTo(-46, 30)
      ..close();
    canvas.drawPath(
      glossPath,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );

    // 5. Mata Glowing Cyan (#4DD0FF) + Ekspresi Adaptif Per Slide
    final double gazeX = dragDelta * 10.0;
    final double blinkPhase = reducedMotion ? 0.0 : (time / (math.pi * 2)) % 1.0;
    final bool isBlinking = !reducedMotion && blinkPhase > 0.94;
    final double eyeScaleY = isBlinking ? 0.14 : 1.0;

    final leftEyeCenter = Offset(-16.5 + gazeX, 1.5);
    final rightEyeCenter = Offset(16.5 + gazeX, 1.5);

    if (w2 > 0.55) {
      // Slide 2: Mata bahagia melengkung (^ ^) saat siap berbelanja
      final happyAlpha = ((w2 - 0.55) / 0.45).clamp(0.0, 1.0);
      _drawHappyEye(canvas, leftEyeCenter, happyAlpha);
      _drawHappyEye(canvas, rightEyeCenter, happyAlpha);
    } else {
      // Slide 0 & 1: Mata oval glowing cyan khas Robot Mediva
      _drawGlowingOvalEye(canvas, leftEyeCenter, eyeScaleY);
      _drawGlowingOvalEye(canvas, rightEyeCenter, eyeScaleY);

      // Slide 1: Garis indikator scan tipis di visor
      if (w1 > 0.25) {
        final double scanY =
            -12 + (reducedMotion ? 16 : (math.sin(time * 3.0) * 0.5 + 0.5) * 28);
        canvas.drawLine(
          Offset(-34, scanY),
          Offset(34, scanY),
          Paint()
            ..color = _cyanGlow.withValues(alpha: 0.28 * w1)
            ..strokeWidth = 1.6,
        );
      }
    }

    // Senyum micro-LED cyan halus (hadir di slide 0 & 2)
    final double smileStrength = (w0 + w2).clamp(0.0, 1.0);
    if (smileStrength > 0.1) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(gazeX * 0.7, 13.5),
          width: 18,
          height: 10,
        ),
        0.2,
        math.pi - 0.4,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..color = _cyanGlow.withValues(alpha: 0.85 * smileStrength),
      );
    }

    canvas.restore();
    canvas.restore();
  }

  void _drawGlowingOvalEye(Canvas canvas, Offset center, double scaleY) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, scaleY);

    // Soft cyan bloom
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 17, height: 22),
      Paint()
        ..color = _cyanGlow.withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    // Inti mata cyan
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 10.5, height: 14.5),
      Paint()..color = _cyanGlow,
    );
    // Catchlight putih kecil agar mata terasa hidup
    if (scaleY > 0.4) {
      canvas.drawCircle(
        const Offset(-2.2, -3.2),
        2.1,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    canvas.restore();
  }

  void _drawHappyEye(Canvas canvas, Offset center, double alpha) {
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..color = _cyanGlow.withValues(alpha: 0.35 * alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = _cyanGlow.withValues(alpha: alpha);

    final rect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + 3),
      width: 16,
      height: 14,
    );
    canvas.drawArc(rect, math.pi + 0.35, math.pi - 0.7, false, glowPaint);
    canvas.drawArc(rect, math.pi + 0.35, math.pi - 0.7, false, arcPaint);
  }

  // ---------------------------------------------------------------------------
  // SLIDE 0: Motion Graphic Asisten AI Kesehatan (Chat Bubble + 2D Mini Capsule)
  // ---------------------------------------------------------------------------
  void _drawSlide0MotionElements(
    Canvas canvas,
    double weight,
    double slideDelta,
  ) {
    final double bob = reducedMotion ? 0.0 : math.sin(time * 2.0 + 1.2) * 5.0;
    final double parallaxX = -slideDelta * 54.0;

    // 1. Gelembung Chat AI mengambang di kanan atas
    canvas.save();
    canvas.translate(252 + parallaxX, 82 + bob);
    canvas.scale(0.84 + 0.16 * weight);

    final bubbleRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-36, -22, 72, 42),
      const Radius.circular(14),
    );
    _drawFrostedBadgeCard(canvas, bubbleRect, weight, accent: _primaryLight);

    // 3 titik typing AI beranimasi bergelombang
    for (int i = 0; i < 3; i++) {
      final double dotBounce =
          reducedMotion ? 0.0 : math.sin(time * 4.0 - i * 0.9) * 3.0;
      canvas.drawCircle(
        Offset(-14.0 + i * 14.0, -1 + dotBounce),
        4.0,
        Paint()
          ..color = (i == 1 ? _cyanGlow : _primaryLight)
              .withValues(alpha: 0.95 * weight),
      );
    }
    canvas.restore();

    // 2. Kapsul 2D Minimalis di kiri bawah
    canvas.save();
    canvas.translate(56 + parallaxX * 0.75, 204 - bob * 0.8);
    canvas.rotate(-0.48 + (reducedMotion ? 0.0 : math.sin(time * 2.0) * 0.08));
    canvas.scale(0.82 + 0.18 * weight);

    final pillBg = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-22, -10, 44, 20),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      pillBg,
      Paint()..color = Colors.white.withValues(alpha: 0.95 * weight),
    );
    canvas.save();
    canvas.clipRRect(pillBg);
    canvas.drawRect(
      const Rect.fromLTWH(-22, -10, 22, 20),
      Paint()..color = _primaryLight.withValues(alpha: 0.95 * weight),
    );
    canvas.restore();
    canvas.drawRRect(
      pillBg,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _primaryBlue.withValues(alpha: 0.25 * weight),
    );
    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // SLIDE 1: Motion Graphic Resep Dokter + Laser Scanner + Perisai Terverifikasi
  // ---------------------------------------------------------------------------
  void _drawSlide1MotionElements(
    Canvas canvas,
    double weight,
    double slideDelta,
  ) {
    final double bob = reducedMotion ? 0.0 : math.sin(time * 2.0 + 0.5) * 5.0;
    final double parallaxX = -slideDelta * 56.0;

    // 1. Kartu Resep 2D dengan efek laser scan di kanan
    canvas.save();
    canvas.translate(256 + parallaxX, 134 + bob);
    canvas.rotate(0.06);
    canvas.scale(0.84 + 0.16 * weight);

    final cardRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-32, -40, 64, 80),
      const Radius.circular(13),
    );
    _drawFrostedBadgeCard(canvas, cardRect, weight, accent: _primaryLight);

    // Header biru kecil di kartu resep
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-23, -30, 20, 12),
        const Radius.circular(4),
      ),
      Paint()..color = _primaryLight.withValues(alpha: 0.9 * weight),
    );
    // Palang kecil putih di dalam badge header kartu
    final miniPlus = Paint()
      ..color = Colors.white.withValues(alpha: weight)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-13, -27), const Offset(-13, -21), miniPlus);
    canvas.drawLine(const Offset(-16, -24), const Offset(-10, -24), miniPlus);

    // Baris teks resep minimalis
    final linePaint = Paint()
      ..color = (isDark ? Colors.white54 : _primaryBlue.withValues(alpha: 0.24))
          .withValues(alpha: 0.45 * weight)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-22, -6), const Offset(18, -6), linePaint);
    canvas.drawLine(const Offset(-22, 6), const Offset(22, 6), linePaint);
    canvas.drawLine(const Offset(-22, 18), const Offset(10, 18), linePaint);

    // Garis laser scan cyan menyapu naik-turun
    final double scanPos =
        reducedMotion ? 0.0 : math.sin(time * 3.0) * 28.0;
    canvas.drawLine(
      Offset(-28, scanPos),
      Offset(28, scanPos),
      Paint()
        ..color = _cyanGlow.withValues(alpha: 0.9 * weight)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRect(
      Rect.fromLTWH(-28, scanPos - 6, 56, 12),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            _cyanGlow.withValues(alpha: 0.22 * weight),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(-28, scanPos - 6, 56, 12)),
    );
    canvas.restore();

    // 2. Perisai Verifikasi Hijau di kiri atas
    canvas.save();
    canvas.translate(58 + parallaxX * 0.8, 94 - bob * 0.8);
    canvas.scale(0.84 + 0.16 * weight);

    final badgeCircle = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-23, -23, 46, 46),
      const Radius.circular(15),
    );
    _drawFrostedBadgeCard(canvas, badgeCircle, weight, accent: _greenBeacon);

    canvas.drawCircle(
      Offset.zero,
      14,
      Paint()..color = _greenBeacon.withValues(alpha: 0.16 * weight),
    );
    final checkPath = Path()
      ..moveTo(-6.5, 0.5)
      ..lineTo(-1.5, 5.5)
      ..lineTo(7.5, -5.0);
    canvas.drawPath(
      checkPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _greenBeacon.withValues(alpha: weight),
    );
    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // SLIDE 2: Motion Graphic Tas Apotek & Status Real-Time Terjamin
  // ---------------------------------------------------------------------------
  void _drawSlide2MotionElements(
    Canvas canvas,
    double weight,
    double slideDelta,
  ) {
    final double bob = reducedMotion ? 0.0 : math.sin(time * 2.0 + 0.3) * 5.0;
    final double parallaxX = -slideDelta * 56.0;

    // 1. Kartu Tas Belanja Apotek Mediva di kanan
    canvas.save();
    canvas.translate(254 + parallaxX, 118 + bob);
    canvas.rotate(-0.05);
    canvas.scale(0.84 + 0.16 * weight);

    final cardRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-30, -30, 60, 60),
      const Radius.circular(16),
    );
    _drawFrostedBadgeCard(canvas, cardRect, weight, accent: _primaryLight);

    // Pegangan tas apotek
    canvas.drawArc(
      const Rect.fromLTWH(-9, -22, 18, 16),
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = _primaryLight.withValues(alpha: weight),
    );
    // Badan tas apotek biru
    final bagRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-16, -13, 32, 28),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      bagRect,
      Paint()..color = _primaryLight.withValues(alpha: 0.94 * weight),
    );
    // Palang medis putih di tas
    final bagCross = Paint()
      ..color = Colors.white.withValues(alpha: weight)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -5), const Offset(0, 7), bagCross);
    canvas.drawLine(const Offset(-6, 1), const Offset(6, 1), bagCross);
    canvas.restore();

    // 2. Badge Status Real-Time di kiri
    canvas.save();
    canvas.translate(58 + parallaxX * 0.8, 164 - bob * 0.9);
    canvas.scale(0.84 + 0.16 * weight);

    final statusPill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-34, -18, 68, 36),
      const Radius.circular(18),
    );
    _drawFrostedBadgeCard(canvas, statusPill, weight, accent: _greenBeacon);

    // Titik hijau live pulsing + 2 garis progress
    final double livePulse =
        reducedMotion ? 1.0 : 0.82 + 0.18 * math.sin(time * 4.0);
    canvas.drawCircle(
      const Offset(-17, 0),
      7.5 * livePulse,
      Paint()..color = _greenBeacon.withValues(alpha: 0.25 * weight),
    );
    canvas.drawCircle(
      const Offset(-17, 0),
      4.2,
      Paint()..color = _greenBeacon.withValues(alpha: weight),
    );

    final barPaint = Paint()
      ..color = _primaryLight.withValues(alpha: 0.72 * weight)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-5, -4), const Offset(20, -4), barPaint);
    canvas.drawLine(
      const Offset(-5, 5),
      const Offset(12, 5),
      Paint()
        ..color = _skyBlue.withValues(alpha: 0.55 * weight)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  void _drawFrostedBadgeCard(
    Canvas canvas,
    RRect rect,
    double weight, {
    required Color accent,
  }) {
    // Soft elevation shadow
    canvas.drawRRect(
      rect.shift(const Offset(0, 6)),
      Paint()
        ..color = accent.withValues(alpha: (isDark ? 0.26 : 0.16) * weight)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    // Frosted card surface
    canvas.drawRRect(
      rect,
      Paint()
        ..color = (isDark ? const Color(0xFF1A2942) : Colors.white)
            .withValues(alpha: 0.94 * weight),
    );
    // Crisp border
    canvas.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accent.withValues(alpha: (isDark ? 0.42 : 0.24) * weight),
    );
  }

  void _drawMicroSparkles(Canvas canvas) {
    final List<(Offset, double, Color, double)> stars = [
      (const Offset(62, 58), 7.0, _skyBlue, 0.0),
      (const Offset(268, 212), 6.0, _cyanGlow, 1.4),
      (const Offset(84, 242), 5.0, _greenBeacon, 2.6),
      (const Offset(234, 46), 5.5, _primaryLight, 3.8),
    ];

    for (final (pos, baseSize, color, phase) in stars) {
      final double twinkle = reducedMotion
          ? 0.85
          : 0.55 + 0.45 * math.sin(time * 2.0 + phase);
      final double r = baseSize * twinkle;
      final path = Path()
        ..moveTo(pos.dx, pos.dy - r)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + r, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + r)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - r, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - r)
        ..close();

      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: 0.80 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MedivaRobot2DPainter oldDelegate) {
    return oldDelegate.pageOffset != pageOffset ||
        oldDelegate.time != time ||
        oldDelegate.isDark != isDark ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}

/// Ikon avatar kompak berbasis kepala 2D Robot Mediva dari layar Onboarding.
/// Cocok digunakan pada FloatingActionButton & header Mediva AI Assistant
/// sebagai pengganti emoji robot.
class MedivaRobotAvatar extends StatelessWidget {
  const MedivaRobotAvatar({
    super.key,
    this.size = 38,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ikon Mediva AI Assistant',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _MedivaRobotAvatarPainter(),
        ),
      ),
    );
  }
}

class _MedivaRobotAvatarPainter extends CustomPainter {
  static const Color _primaryBlue = Color(0xFF1565C0);
  static const Color _primaryLight = Color(0xFF1976D2);
  static const Color _skyBlue = Color(0xFF42A5F5);
  static const Color _cyanGlow = Color(0xFF4DD0FF);
  static const Color _visorDark = Color(0xFF0A2350);
  static const Color _visorDeep = Color(0xFF05132E);
  static const Color _ceramicTop = Color(0xFFFFFFFF);
  static const Color _ceramicMid = Color(0xFFE8F1FC);
  static const Color _ceramicShade = Color(0xFFC5DCF7);
  static const Color _greenBeacon = Color(0xFF4CAF50);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 100.0;
    canvas.save();
    canvas.translate(
      (size.width - 100.0 * scale) / 2,
      (size.height - 100.0 * scale) / 2,
    );
    canvas.scale(scale);

    // 1. Antena & Green Beacon khas Robot Mediva
    canvas.drawLine(
      const Offset(50, 26),
      const Offset(50, 14),
      Paint()
        ..color = _ceramicMid
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(50, 11.5),
      9.0,
      Paint()
        ..color = _greenBeacon.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      const Offset(50, 11.5),
      5.4,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [Color(0xFFA5D6A7), Color(0xFF66BB6A), _greenBeacon],
        ).createShader(const Rect.fromLTWH(44, 6, 12, 12)),
    );
    canvas.drawCircle(
      const Offset(48.4, 9.8),
      1.5,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );

    // 2. Ear-pods Kiri & Kanan (Mediva Blue + aksen cyan)
    for (final side in [-1.0, 1.0]) {
      final cx = 50.0 + side * 41.0;
      final earRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 56), width: 12.5, height: 26),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        earRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_skyBlue, _primaryLight, _primaryBlue],
          ).createShader(earRect.outerRect),
      );
      canvas.drawLine(
        Offset(cx + side * 2.2, 49.5),
        Offset(cx + side * 2.2, 62.5),
        Paint()
          ..color = _cyanGlow
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Kepala Ceramic White Glossy
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(50, 56), width: 78, height: 64),
      const Radius.circular(30),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.55),
          radius: 1.15,
          colors: [_ceramicTop, _ceramicMid, _ceramicShade],
          stops: [0.0, 0.58, 1.0],
        ).createShader(headRect.outerRect),
    );
    canvas.drawRRect(
      headRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.75),
    );

    // Kilau atas kepala
    canvas.drawArc(
      const Rect.fromLTWH(20, 28, 42, 16),
      math.pi * 1.1,
      math.pi * 0.65,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.9),
    );

    // 4. Visor Gelap Futuristik
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(50, 58), width: 62, height: 39),
      const Radius.circular(18),
    );
    canvas.drawRRect(
      visorRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10316B), _visorDark, _visorDeep],
        ).createShader(visorRect.outerRect),
    );
    canvas.drawRRect(
      visorRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _skyBlue.withValues(alpha: 0.4),
    );

    // Kilau diagonal visor
    canvas.save();
    canvas.clipRRect(visorRect);
    final gloss = Path()
      ..moveTo(22, 36)
      ..lineTo(39, 36)
      ..lineTo(27, 80)
      ..lineTo(13, 80)
      ..close();
    canvas.drawPath(gloss, Paint()..color = Colors.white.withValues(alpha: 0.10));

    // 5. Mata Glowing Cyan (#4DD0FF) + Catchlight
    for (final eyeX in [37.5, 62.5]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(eyeX, 55.5), width: 14, height: 18),
        Paint()
          ..color = _cyanGlow.withValues(alpha: 0.38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(eyeX, 55.5), width: 9.2, height: 12.8),
        Paint()..color = _cyanGlow,
      );
      canvas.drawCircle(
        Offset(eyeX - 1.8, 52.6),
        2.0,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
    }

    // Senyum micro-LED cyan ramah
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(50, 65.5), width: 15, height: 8.5),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = _cyanGlow.withValues(alpha: 0.9),
    );

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MedivaRobotAvatarPainter oldDelegate) => false;
}
