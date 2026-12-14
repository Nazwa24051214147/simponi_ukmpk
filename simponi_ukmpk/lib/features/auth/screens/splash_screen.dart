import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/app.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<Offset> _logoSlide;

  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _lineExpand;

  late final Animation<double> _taglineOpacity;
  late final Animation<Offset> _taglineSlide;

  late final Animation<double> _footerOpacity;

  bool _minDurationDone = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );

    _logoOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.80, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );
    _logoSlide = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _titleOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.65, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.25, 0.68, curve: Curves.easeOutCubic),
      ),
    );
    _lineExpand = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.40, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _taglineOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.50, 0.88, curve: Curves.easeOut),
    );
    _taglineSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.50, 0.88, curve: Curves.easeOutCubic),
      ),
    );

    _footerOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.68, 1.0, curve: Curves.easeOut),
    );

    _controller.forward();

    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      _minDurationDone = true;
      _tryNavigate();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tryNavigate() {
    if (_hasNavigated || !_minDurationDone || !mounted) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isInitialized) return;

    _hasNavigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const AuthGate(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOut,
            ),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isInitialized && _minDurationDone && !_hasNavigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryNavigate());
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isCompact = screenWidth < 360;
    final isShort = screenHeight < 620;
    final isTablet = screenWidth >= 600;
    final logoSize = isShort
        ? 92.0
        : (isCompact ? 112.0 : (isTablet ? 154.0 : 136.0));

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FF),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Soft ambient teal glow top-right
          Positioned(
            top: -110,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppTheme.teal.withValues(alpha: 0.10),
                      AppTheme.teal.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Soft ambient deep navy glow bottom-left
          Positioned(
            bottom: -120,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppTheme.deepNavy.withValues(alpha: 0.08),
                      AppTheme.deepNavy.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                      minWidth: constraints.maxWidth,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isCompact ? 20 : 28,
                            vertical: isShort ? 16 : 28,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Floating SIMPONI monogram with soft halo
                              FadeTransition(
                                opacity: _logoOpacity,
                                child: SlideTransition(
                                  position: _logoSlide,
                                  child: ScaleTransition(
                                    scale: _logoScale,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Container(
                                          width: logoSize + 44,
                                          height: logoSize + 44,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: RadialGradient(
                                              colors: [
                                                Colors.white
                                                    .withValues(alpha: 0.95),
                                                const Color(0xFFF0F6FF)
                                                    .withValues(alpha: 0.0),
                                              ],
                                            ),
                                          ),
                                        ),
                                        CustomPaint(
                                          size: Size(logoSize, logoSize),
                                          painter: _SimponiLogoPainter(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              SizedBox(height: isShort ? 12 : 18),

                              // Wordmark: SIMPONI + animated expanding lines around UKMPK
                              FadeTransition(
                                opacity: _titleOpacity,
                                child: SlideTransition(
                                  position: _titleSlide,
                                  child: Column(
                                    children: [
                                      Text(
                                        'SIMPONI',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: isCompact
                                              ? 30
                                              : (isTablet ? 40 : 35),
                                          fontWeight: FontWeight.w900,
                                          color: AppTheme.deepNavy,
                                          letterSpacing: 3.0,
                                          height: 1.05,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      AnimatedBuilder(
                                        animation: _lineExpand,
                                        builder: (context, child) {
                                          final lineW =
                                              30.0 * _lineExpand.value;
                                          return Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: lineW,
                                                height: 2.2,
                                                decoration: BoxDecoration(
                                                  color: AppTheme.teal,
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                ),
                                              ),
                                              if (lineW > 0)
                                                const SizedBox(width: 10),
                                              child!,
                                              if (lineW > 0)
                                                const SizedBox(width: 10),
                                              Container(
                                                width: lineW,
                                                height: 2.2,
                                                decoration: BoxDecoration(
                                                  color: AppTheme.teal,
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                        child: Text(
                                          'U K M P K',
                                          style: TextStyle(
                                            fontSize: isCompact
                                                ? 12.5
                                                : (isTablet ? 14.5 : 13.5),
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.teal,
                                            letterSpacing: 3.6,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              SizedBox(height: isShort ? 14 : 20),

                              // Organization identity & tagline
                              FadeTransition(
                                opacity: _taglineOpacity,
                                child: SlideTransition(
                                  position: _taglineSlide,
                                  child: Column(
                                    children: [
                                      Text(
                                        'UKM Peduli Kemanusiaan UNESA',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: isCompact
                                              ? 12.5
                                              : (isTablet ? 14.5 : 13.5),
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.deepNavy
                                              .withValues(alpha: 0.78),
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.teal
                                              .withValues(alpha: 0.10),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: const Text(
                                          'Together We Care',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.teal,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              SizedBox(height: isShort ? 28 : 48),

                              // Minimalist progress indicator
                              FadeTransition(
                                opacity: _footerOpacity,
                                child: SizedBox(
                                  width: isTablet ? 140 : 112,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      minHeight: 3,
                                      backgroundColor: AppTheme.deepNavy
                                          .withValues(alpha: 0.10),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        AppTheme.teal,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Vector painter for the SIMPONI intertwined S-monogram logo.
class _SimponiLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final navyPaint = Paint()
      ..color = AppTheme.deepNavy
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final tealPaint = Paint()
      ..color = AppTheme.teal
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Top-right circular head (Deep Navy)
    canvas.drawCircle(
      Offset(w * 0.73, h * 0.16),
      w * 0.105,
      navyPaint,
    );

    // Top swooping curve (Deep Navy)
    final topSwoosh = Path()
      ..moveTo(w * 0.14, h * 0.36)
      ..cubicTo(
        w * 0.32,
        h * 0.08,
        w * 0.56,
        h * 0.06,
        w * 0.68,
        h * 0.25,
      )
      ..cubicTo(
        w * 0.74,
        h * 0.34,
        w * 0.80,
        h * 0.31,
        w * 0.84,
        h * 0.26,
      )
      ..cubicTo(
        w * 0.85,
        h * 0.42,
        w * 0.76,
        h * 0.49,
        w * 0.62,
        h * 0.41,
      )
      ..cubicTo(
        w * 0.45,
        h * 0.31,
        w * 0.28,
        h * 0.28,
        w * 0.14,
        h * 0.36,
      )
      ..close();
    canvas.drawPath(topSwoosh, navyPaint);

    // Middle-to-right S-ribbon (Teal)
    final middleRibbon = Path()
      ..moveTo(w * 0.18, h * 0.37)
      ..cubicTo(
        w * 0.36,
        h * 0.30,
        w * 0.64,
        h * 0.40,
        w * 0.76,
        h * 0.56,
      )
      ..cubicTo(
        w * 0.85,
        h * 0.69,
        w * 0.78,
        h * 0.86,
        w * 0.60,
        h * 0.90,
      )
      ..cubicTo(
        w * 0.70,
        h * 0.77,
        w * 0.68,
        h * 0.62,
        w * 0.52,
        h * 0.56,
      )
      ..cubicTo(
        w * 0.34,
        h * 0.50,
        w * 0.24,
        h * 0.62,
        w * 0.42,
        h * 0.74,
      )
      ..cubicTo(
        w * 0.22,
        h * 0.68,
        w * 0.10,
        h * 0.50,
        w * 0.18,
        h * 0.37,
      )
      ..close();
    canvas.drawPath(middleRibbon, tealPaint);

    // Bottom-right cradling curve (Deep Navy)
    final bottomSwoosh = Path()
      ..moveTo(w * 0.29, h * 0.85)
      ..cubicTo(
        w * 0.52,
        h * 0.94,
        w * 0.72,
        h * 0.80,
        w * 0.68,
        h * 0.58,
      )
      ..cubicTo(
        w * 0.65,
        h * 0.48,
        w * 0.58,
        h * 0.44,
        w * 0.50,
        h * 0.43,
      )
      ..cubicTo(
        w * 0.61,
        h * 0.52,
        w * 0.60,
        h * 0.72,
        w * 0.43,
        h * 0.79,
      )
      ..cubicTo(
        w * 0.38,
        h * 0.81,
        w * 0.33,
        h * 0.83,
        w * 0.29,
        h * 0.85,
      )
      ..close();
    canvas.drawPath(bottomSwoosh, navyPaint);

    // Bottom-left circular head (Teal)
    canvas.drawCircle(
      Offset(w * 0.22, h * 0.76),
      w * 0.095,
      tealPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
