import 'dart:math' as math;
import 'package:expense_trace/utilities/app_image_path.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _orbitController;
  late final AnimationController _reverseOrbitController;
  late final AnimationController _satelliteController;
  late final AnimationController _shimmerController;
  late final AnimationController _breatheController;
  late final AnimationController _floatController;
  late final AnimationController _pulseController;

  late final Animation<double> _ringsFade;
  late final Animation<double> _ringsScale;
  late final Animation<double> _emblemFade;
  late final Animation<double> _emblemScale;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;

  bool _isEmblemPressed = false;
  bool _isEmblemHovered = false;

  static const _entranceCurve = Cubic(0.16, 1.0, 0.3, 1.0);
  static const _flareCurve = Cubic(0.4, 0.0, 0.2, 1.0);

  @override
  void initState() {
    super.initState();

    // Coordinated entrance timeline (0ms - 950ms)
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );

    _ringsFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.74, curve: _entranceCurve),
    );
    _ringsScale = Tween<double>(begin: 0.85, end: 1.0).animate(_ringsFade);

    _emblemFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.16, 0.79, curve: _entranceCurve),
    );
    _emblemScale = Tween<double>(begin: 0.85, end: 1.0).animate(_emblemFade);

    _titleFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.32, 1.0, curve: _entranceCurve),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 16),
      end: Offset.zero,
    ).animate(_titleFade);

    // 1. Outer gyro orbit (20s linear)
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();

    // 2. Middle dashed ring counter-rotation (12s linear reverse)
    _reverseOrbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    // 3. Quantum flare pip (8s cubic-bezier(0.4, 0, 0.2, 1))
    _satelliteController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    // 4. Brand text shimmer (4s ease-in-out)
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    // 5. Emblem breathing glow (3.5s ease-in-out)
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500),
    )..repeat(reverse: true);

    // 6. Soft vertical float on hero cluster (4.5s ease-in-out)
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )..repeat(reverse: true);

    // 7. Ambient background pulse (2.4s ease-in-out)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _orbitController.dispose();
    _reverseOrbitController.dispose();
    _satelliteController.dispose();
    _shimmerController.dispose();
    _breatheController.dispose();
    _floatController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // A. Dynamic Ambient Glow Meshes
          _AmbientGlowField(
            screenSize: screenSize,
            pulseController: _pulseController,
            reduceMotion: reduceMotion,
          ),

          // B. Subtle Radial Dot Grid Pattern
          Positioned.fill(
            child: CustomPaint(
              painter: _QuantumDotGridPainter(),
            ),
          ),

          // C. Centered Hero Cluster: Medallion + Orbital Rings + Title
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildOrbitalMedallion(reduceMotion),
                    const SizedBox(height: 24),
                    _buildBrandTitle(reduceMotion),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrbitalMedallion(bool reduceMotion) {
    final cluster = SizedBox(
      width: 224,
      height: 224,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Outer Gyro Orbit with Satellites (20s)
          RotationTransition(
            turns: _orbitController,
            child: Container(
              width: 224,
              height: 224,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF4FDBC8).withValues(alpha: 0.25),
                  width: 1.0,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: -6,
                    left: 112 - 6,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF4FDBC8),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4FDBC8),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -4,
                    left: 112 - 4,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF44E2CD),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF44E2CD),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. Middle Counter-Rotating Dashed Orbit Ring (12s reverse)
          AnimatedBuilder(
            animation: _reverseOrbitController,
            builder: (context, child) {
              return Transform.rotate(
                angle: reduceMotion
                    ? 0
                    : -_reverseOrbitController.value * 2 * math.pi,
                child: child,
              );
            },
            child: CustomPaint(
              size: const Size(192, 192),
              painter: _DashedCirclePainter(
                color: const Color(0xFF14B8A6).withValues(alpha: 0.40),
                strokeWidth: 1.0,
                dashes: 32,
                gapRatio: 0.45,
              ),
            ),
          ),

          // 3. Inner Ambient Glow Ring
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                startAngle: math.pi * 0.75,
                colors: [
                  const Color(0xFF14B8A6).withValues(alpha: 0.28),
                  const Color(0xFF03C6B2).withValues(alpha: 0.18),
                  Colors.transparent,
                  const Color(0xFF14B8A6).withValues(alpha: 0.28),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF14B8A6).withValues(alpha: 0.18),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),

          // 4. Frosted Glassmorphic Logo Medallion Core (128x128)
          AnimatedBuilder(
            animation: Listenable.merge([_entranceController, _breatheController]),
            builder: (context, child) {
              final breathe = reduceMotion
                  ? 0.5
                  : Curves.easeInOut.transform(_breatheController.value);
              final entryOpacity = reduceMotion ? 1.0 : _emblemFade.value;
              final entryScale = reduceMotion ? 1.0 : _emblemScale.value;
              final interactScale =
                  _isEmblemPressed ? 0.96 : (_isEmblemHovered ? 1.05 : 1.0);
              final glowAlpha = _isEmblemHovered
                  ? 0.75
                  : (0.35 + (breathe * 0.30));
              final glowBlur = _isEmblemHovered
                  ? 60.0
                  : (35.0 + (breathe * 20.0));
              final glowColor = Color.lerp(
                const Color(0xFF14B8A6),
                const Color(0xFF4FDBC8),
                _isEmblemHovered ? 1.0 : breathe,
              )!;

              return Opacity(
                opacity: entryOpacity,
                child: Transform.scale(
                  scale: entryScale * interactScale,
                  child: MouseRegion(
                    onEnter: (_) => setState(() => _isEmblemHovered = true),
                    onExit: (_) => setState(() => _isEmblemHovered = false),
                    child: GestureDetector(
                      onTapDown: (_) =>
                          setState(() => _isEmblemPressed = true),
                      onTapUp: (_) =>
                          setState(() => _isEmblemPressed = false),
                      onTapCancel: () =>
                          setState(() => _isEmblemPressed = false),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: _entranceCurve,
                        width: 128,
                        height: 128,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          color: const Color(0xFF050505)
                              .withValues(alpha: 0.85),
                          border: Border.all(
                            color: const Color(0xFF4FDBC8)
                                .withValues(alpha: 0.30),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: glowColor.withValues(alpha: glowAlpha),
                              blurRadius: glowBlur,
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Glass reflection highlight
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.15),
                        Colors.white.withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
                // Central Neon Emblem
                Image.asset(
                  AppImagePath.splash,
                  width: 96,
                  height: 96,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),

          // 5. Fast Rotating Quantum Flare Pip (8s)
          AnimatedBuilder(
            animation: _satelliteController,
            builder: (context, child) {
              final turns = reduceMotion
                  ? 0.0
                  : _flareCurve.transform(_satelliteController.value);
              return Transform.rotate(
                angle: turns * 2 * math.pi,
                child: child,
              );
            },
            child: SizedBox(
              width: 224,
              height: 224,
              child: Align(
                alignment: Alignment.topLeft,
                child: Transform.translate(
                  offset: const Offset(12, 12),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF71F8E4),
                          blurRadius: 14,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_entranceController, _floatController]),
      builder: (context, child) {
        final floatOffset = reduceMotion
            ? 0.0
            : -5.0 * Curves.easeInOut.transform(_floatController.value);
        final entryOpacity = reduceMotion ? 1.0 : _ringsFade.value;
        final entryScale = reduceMotion ? 1.0 : _ringsScale.value;

        return Opacity(
          opacity: entryOpacity,
          child: Transform.translate(
            offset: Offset(0, floatOffset),
            child: Transform.scale(
              scale: entryScale,
              child: child,
            ),
          ),
        );
      },
      child: cluster,
    );
  }

  Widget _buildBrandTitle(bool reduceMotion) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _entranceController,
        _shimmerController,
        _breatheController,
      ]),
      builder: (context, child) {
        final entryOpacity = reduceMotion ? 1.0 : _titleFade.value;
        final entrySlide = reduceMotion ? Offset.zero : _titleSlide.value;
        final breathe = reduceMotion
            ? 0.5
            : Curves.easeInOut.transform(_breatheController.value);
        final shimmerShift =
            reduceMotion ? 0.0 : (_shimmerController.value * 2.4 - 1.2);

        return Opacity(
          opacity: entryOpacity,
          child: Transform.translate(
            offset: entrySlide + Offset(0, -1.0 * breathe),
            child: ShaderMask(
              shaderCallback: (bounds) {
                return LinearGradient(
                  begin: Alignment(shimmerShift - 1.2, -0.25),
                  end: Alignment(shimmerShift + 1.2, 0.25),
                  colors: const [
                    Colors.white,
                    Color(0xFF62FAE3),
                    Color(0xFF2DD4BF),
                    Color(0xFF14B8A6),
                    Colors.white,
                  ],
                  stops: const [0.10, 0.35, 0.50, 0.68, 0.90],
                ).createShader(bounds);
              },
              blendMode: BlendMode.srcIn,
              child: Text(
                'EXPENSE TRACE',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 34,
                  height: 42 / 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: const Color(0xFF4FDBC8)
                          .withValues(alpha: 0.40 + (breathe * 0.35)),
                      blurRadius: 10 + (breathe * 14),
                    ),
                    Shadow(
                      color: const Color(0xFF14B8A6)
                          .withValues(alpha: 0.20 + (breathe * 0.25)),
                      blurRadius: 20 + (breathe * 15),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AmbientGlowField extends StatelessWidget {
  final Size screenSize;
  final AnimationController pulseController;
  final bool reduceMotion;

  const _AmbientGlowField({
    required this.screenSize,
    required this.pulseController,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          // Center pulsing primary-container glow
          Positioned(
            top: screenSize.height * 0.5 - 192,
            left: screenSize.width * 0.5 - 192,
            child: AnimatedBuilder(
              animation: pulseController,
              builder: (context, child) {
                final alpha = reduceMotion
                    ? 0.20
                    : 0.14 + (Curves.easeInOut.transform(pulseController.value) * 0.10);
                return Container(
                  width: 384,
                  height: 384,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF14B8A6).withValues(alpha: alpha),
                        blurRadius: 110,
                        spreadRadius: 36,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          // Upper-center secondary-container glow
          Positioned(
            top: screenSize.height * 0.33 - 144,
            left: screenSize.width * 0.5 - 144,
            child: Container(
              width: 288,
              height: 288,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF03C6B2).withValues(alpha: 0.15),
                    blurRadius: 80,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          // Bottom-center primary horizon glow
          Positioned(
            bottom: 40,
            left: screenSize.width * 0.5 - 160,
            child: Container(
              width: 320,
              height: 160,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(160),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4FDBC8).withValues(alpha: 0.10),
                    blurRadius: 90,
                    spreadRadius: 24,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantumDotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.max(size.width, size.height) * 0.5;
    final dotPaint = Paint()..style = PaintingStyle.fill;

    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        final dist = (Offset(x, y) - center).distance;
        final t = (dist / maxRadius).clamp(0.0, 1.0);
        // Radial mask matching 0% -> 0.8, 70% -> 0.15, 100% -> 0.0 at 15% layer opacity
        final maskAlpha = t <= 0.7
            ? 0.8 - (0.65 * (t / 0.7))
            : 0.15 * (1.0 - (t - 0.7) / 0.3);
        final alpha = (maskAlpha * 0.15).clamp(0.0, 1.0);
        if (alpha <= 0.004) continue;

        dotPaint.color = const Color(0xFF4FDBC8).withValues(alpha: alpha);
        canvas.drawCircle(Offset(x, y), 0.75, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final int dashes;
  final double gapRatio;

  const _DashedCirclePainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.dashes = 32,
    this.gapRatio = 0.45,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const totalAngle = 2 * math.pi;
    final arcAngle = totalAngle / dashes;
    final dashSweep = arcAngle * (1 - gapRatio);

    for (int i = 0; i < dashes; i++) {
      final startAngle = i * arcAngle;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dashSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashes != dashes ||
        oldDelegate.gapRatio != gapRatio;
  }
}
