import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_theme.dart';
import '../data/repo/auth_repository.dart';
import 'app_routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // ── 1. Animasi masuk (ikon + nama + petunjuk) ─────────────────────────────
  late final AnimationController _introCtrl;
  late final Animation<double> _iconOpacity;
  late final Animation<double> _iconScale;
  late final Animation<double> _nameOpacity;
  late final Animation<Offset> _nameSlide;

  // ── 2. Animasi denyut halus agar layar terasa hidup & interaktif ──────────
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulse;

  // ── 3. Animasi lingkaran putih membesar menuju halaman berikutnya ─────────
  late final AnimationController _exitCtrl;
  late final Animation<double> _exitRadius;

  String? _nextRoute;
  Offset? _tapOrigin;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    _iconOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.00, 0.45, curve: Curves.easeOut),
    );
    _iconScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.00, 0.65, curve: Curves.easeOutBack),
      ),
    );

    _nameOpacity = CurvedAnimation(
      parent: _introCtrl,
      curve: const Interval(0.25, 0.85, curve: Curves.easeOut),
    );
    _nameSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.25, 0.90, curve: Curves.easeOutCubic),
      ),
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(
      parent: _pulseCtrl,
      curve: Curves.easeInOutSine,
    );

    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _exitRadius = CurvedAnimation(
      parent: _exitCtrl,
      curve: Curves.easeInOutCubic,
    );
    _exitCtrl.addStatusListener(_onExitDone);

    _boot();
  }

  Future<void> _boot() async {
    final sessionFuture = _checkSession();
    _introCtrl.forward();
    _nextRoute = await sessionFuture;

    // Tunggu agak lama agar tampilan splash sempat dinikmati, lalu lanjut
    // otomatis kecuali user sudah tap lebih dulu.
    await Future.delayed(const Duration(milliseconds: 2700));
    if (mounted && !_exiting) {
      _triggerExit(null);
    }
  }

  Future<String> _checkSession() async {
    final session = context.read<SessionRepository>();
    final logged = await session.isLoggedIn();
    final seen = await session.hasSeenOnboarding();
    return logged
        ? AppRoutes.home
        : (seen ? AppRoutes.signIn : AppRoutes.onboarding);
  }

  void _triggerExit(Offset? origin) {
    if (_exiting || !mounted) return;
    setState(() {
      _exiting = true;
      _tapOrigin = origin;
    });
    HapticFeedback.lightImpact();
    _exitCtrl.forward();
  }

  void _onExitDone(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      Navigator.pushReplacementNamed(
        context,
        _nextRoute ?? AppRoutes.signIn,
        arguments: 'from_splash',
      );
    }
  }

  @override
  void dispose() {
    _exitCtrl.removeStatusListener(_onExitDone);
    _introCtrl.dispose();
    _pulseCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final center = Offset(size.width / 2, size.height / 2);

    return Scaffold(
      backgroundColor: AppColors.primary,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => _triggerExit(details.localPosition),
        child: AnimatedBuilder(
          animation: Listenable.merge([_introCtrl, _pulseCtrl, _exitCtrl]),
          builder: (context, _) {
            final origin = _tapOrigin ?? center;
            // Jari-jari terjauh dari titik tap/tengah ke 4 sudut layar
            final maxR = [
              (origin - Offset.zero).distance,
              (origin - Offset(size.width, 0)).distance,
              (origin - Offset(0, size.height)).distance,
              (origin - Offset(size.width, size.height)).distance,
            ].reduce(max);

            return Stack(
              fit: StackFit.expand,
              children: [
                // ── Konten utama ───────────────────────────────────────────
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Ikon dengan ring denyut interaktif
                      Opacity(
                        opacity: _iconOpacity.value.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: _iconScale.value * (1.0 + _pulse.value * 0.03),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 118 + (_pulse.value * 14),
                                height: 118 + (_pulse.value * 14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(
                                    alpha: 0.14 * (1.0 - _pulse.value * 0.5),
                                  ),
                                ),
                              ),
                              _buildIconBox(),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Nama app
                      FadeTransition(
                        opacity: _nameOpacity,
                        child: SlideTransition(
                          position: _nameSlide,
                          child: const Text(
                            'Pelari Kalcer',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Lingkaran putih membesar halus dari titik sentuh ───────
                if (_exitRadius.value > 0)
                  CustomPaint(
                    painter: _CircleRevealPainter(
                      center: origin,
                      radius: _exitRadius.value * (maxR + 4),
                      color: Colors.white,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildIconBox() {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: const Icon(
        Icons.directions_run_rounded,
        color: AppColors.primary,
        size: 58,
      ),
    );
  }
}

class _CircleRevealPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final Color color;

  const _CircleRevealPainter({
    required this.center,
    required this.radius,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_CircleRevealPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.center != center ||
      oldDelegate.color != color;
}
