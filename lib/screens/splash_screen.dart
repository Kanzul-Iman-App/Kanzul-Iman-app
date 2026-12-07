import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Size of the logo on the Android launch screen (tool/make_icons.py), so the
/// animation starts exactly where the system splash leaves off.
const double kNativeSplashLogo = 120;

const _gold = Color(0xFFE9B75E);

/// Animated launch screen: the logo grows out of the system splash with a
/// golden glow, a light sweeps across it and the app name fades in. Moves on
/// once the animation has played and [ready] has completed.
class SplashScreen extends StatefulWidget {
  final Future<void> ready;
  final WidgetBuilder next;
  const SplashScreen({super.key, required this.ready, required this.next});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);

  late final _grow = CurvedAnimation(
      parent: _intro, curve: const Interval(0, 0.45, curve: Curves.easeOutBack));
  late final _glow = CurvedAnimation(
      parent: _intro, curve: const Interval(0.1, 0.5, curve: Curves.easeOut));
  late final _sweep = CurvedAnimation(
      parent: _intro, curve: const Interval(0.42, 0.8, curve: Curves.easeInOut));
  late final _title = CurvedAnimation(
      parent: _intro, curve: const Interval(0.5, 0.82, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    // Move on even if loading failed: the error is logged, and staying on
    // the splash forever would be worse.
    final ready = widget.ready.catchError((Object e, StackTrace s) {
      debugPrint('Splash: loading failed: $e\n$s');
    });
    Future.wait([_intro.forward().orCancel.catchError((_) {}), ready])
        .then((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, _, _) => widget.next(context),
        transitionsBuilder: (context, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ));
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final target = math.min(size.width * 0.72, 320.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.black,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedBuilder(
          animation: Listenable.merge([_intro, _pulse]),
          builder: (context, _) {
            final logo = kNativeSplashLogo +
                (target - kNativeSplashLogo) * _grow.value;
            final glow = _glow.value * (0.75 + 0.25 * _pulse.value);
            return Stack(fit: StackFit.expand, children: [
              // Deep green light behind everything, like the logo's sky.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.9,
                    colors: [
                      Color.lerp(
                          Colors.black, const Color(0xFF0D3324), _glow.value)!,
                      Colors.black,
                    ],
                  ),
                ),
              ),
              // Golden halo.
              Center(
                child: OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Container(
                    width: logo * 1.5,
                    height: logo * 1.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        _gold.withValues(alpha: 0.45 * glow),
                        _gold.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              ),
              // The logo stays centred, where the system splash drew it.
              Center(
                child: SizedBox(
                  width: logo,
                  height: logo,
                  child: ShaderMask(
                    blendMode: BlendMode.srcATop,
                    shaderCallback: (rect) => _sweepShader(rect, _sweep.value),
                    child: Image.asset('assets/images/logo.png',
                        filterQuality: FilterQuality.medium),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: size.height / 2 + target / 2 + 28,
                child: Opacity(
                  opacity: _title.value,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - _title.value)),
                    child: const Column(children: [
                      Text('Kanzul Iman',
                          style: TextStyle(
                              color: _gold,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2)),
                      SizedBox(height: 6),
                      Text('Quran · Translation · Namaz',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              letterSpacing: 1)),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  /// A diagonal band of light that crosses the logo as [t] goes 0 → 1.
  static Shader _sweepShader(Rect rect, double t) {
    if (t <= 0 || t >= 1) {
      return const LinearGradient(colors: [Colors.transparent, Colors.transparent])
          .createShader(rect);
    }
    final c = -0.3 + 1.6 * t;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: [
        (c - 0.15).clamp(0.0, 1.0),
        c.clamp(0.0, 1.0),
        (c + 0.15).clamp(0.0, 1.0),
      ],
      colors: [
        Colors.white.withValues(alpha: 0),
        Colors.white.withValues(alpha: 0.55),
        Colors.white.withValues(alpha: 0),
      ],
    ).createShader(rect);
  }
}
