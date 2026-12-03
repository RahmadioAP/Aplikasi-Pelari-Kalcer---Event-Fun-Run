import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

class _RunnerParticle {
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double radius;
  final Color color;

  _RunnerParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.maxLife,
    required this.radius,
    required this.color,
  }) : life = maxLife;
}

class _FloatingCallout {
  double x;
  double y;
  double life;
  final double maxLife;
  final String text;
  final Color color;

  _FloatingCallout({
    required this.x,
    required this.y,
    required this.text,
    this.color = Colors.white,
    this.maxLife = 0.95,
  }) : life = maxLife;
}

/// Header bergradien oranye dengan panggung animasi lari interaktif yang
/// menonjol, khusus untuk halaman login (`SignInScreen`).
///
/// Fitur interaktif:
/// - **Ketuk Trek / Pelari**: Pelari melompat tinggi disertai riak sentuhan,
///   percikan partikel sepatu, dan lonjakan kecepatan untuk menyalip *pacer*.
/// - **Geser Horizontal**: Pengguna dapat menarik/mendorong pelari maju atau
///   mundur di lintasan secara langsung.
/// - **Final Kick**: Otomatis sprint penuh saat [isSprinting] aktif (proses login).
class RunningLoginHeader extends StatefulWidget {
  final Widget child;
  final bool isSprinting;
  final bool formReady;

  const RunningLoginHeader({
    super.key,
    required this.child,
    this.isSprinting = false,
    this.formReady = false,
  });

  @override
  State<RunningLoginHeader> createState() => _RunningLoginHeaderState();
}

class _RunningLoginHeaderState extends State<RunningLoginHeader>
    with TickerProviderStateMixin {
  static const double _baseSpeed = 1.18;
  static const double _baseLean = 0.27;
  static const double _basePacerLead = 26;

  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _animationsDisabled = false;

  // Fisika gerakan kontinu
  double _currentSpeed = _baseSpeed;
  double _currentLean = _baseLean;
  double _stridePhase = 0.4;
  double _pacerStridePhase = 1.9;
  double _trackScroll = 0;
  double _horizonPhase = 0;
  double _pacerRelativeX = _basePacerLead;

  // Interaksi sentuh & geser
  double _boost = 0;
  double _jumpPhase = 0;
  bool _isJumping = false;
  double _dragOffsetX = 0;
  double _dragVelocityX = 0;
  bool _isDragging = false;
  Offset? _ripplePos;
  double _rippleProgress = 0;
  double _lastWidth = 360;

  final List<_RunnerParticle> _particles = [];
  final List<_FloatingCallout> _callouts = [];
  final Map<int, double> _lastMilestoneX = {};
  final math.Random _rng = math.Random(11);
  final ValueNotifier<int> _repaintTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disabled != _animationsDisabled || (!_ticker.isActive && !disabled)) {
      _animationsDisabled = disabled;
      if (disabled) {
        _ticker.stop();
        _lastElapsed = Duration.zero;
      } else if (!_ticker.isActive) {
        _lastElapsed = Duration.zero;
        _ticker.start();
      }
    }
  }

  @override
  void didUpdateWidget(covariant RunningLoginHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSprinting && widget.isSprinting && !_animationsDisabled) {
      _boost = math.max(_boost, 1.0);
      _spawnCallout('FINAL KICK!', color: const Color(0xFFFFF176));
    } else if (!oldWidget.formReady && widget.formReady && !_animationsDisabled) {
      _boost = math.max(_boost, 0.45);
      _spawnCallout('SIAP LARI!');
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaintTick.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(
      0.0,
      0.05,
    );
    _lastElapsed = elapsed;
    if (dt <= 0) return;

    final targetSpeed =
        (_baseSpeed +
                _boost * 1.35 +
                (widget.isSprinting ? 0.90 : 0.0) +
                _dragVelocityX * 0.0028)
            .clamp(0.45, 3.4);
    final targetLean =
        (_baseLean +
                _boost * 0.12 +
                (widget.isSprinting ? 0.10 : 0.0) +
                (_dragVelocityX * 0.00055))
            .clamp(0.06, 0.50);

    final blend = math.min(1.0, dt * 6.5);
    _currentSpeed += (targetSpeed - _currentSpeed) * blend;
    _currentLean += (targetLean - _currentLean) * blend;

    _stridePhase =
        (_stridePhase + dt * _currentSpeed * 2 * math.pi * 1.32) %
        (2 * math.pi * 1000);
    _pacerStridePhase =
        (_pacerStridePhase + dt * 1.10 * 2 * math.pi * 1.32) %
        (2 * math.pi * 1000);
    _trackScroll += dt * _currentSpeed * 145.0;
    _horizonPhase =
        (_horizonPhase + dt * _currentSpeed * 1.45) % (2 * math.pi * 1000);

    // Update posisi relatif pacer agar bisa disalip saat boost / geser maju
    final prevPacerRel = _pacerRelativeX;
    final targetPacerRel =
        _basePacerLead -
        _boost * 78.0 -
        (widget.isSprinting ? 55.0 : 0.0) -
        _dragOffsetX * 0.65;
    _pacerRelativeX +=
        (targetPacerRel - _pacerRelativeX) * math.min(1.0, dt * 2.8);
    if (prevPacerRel > 6 && _pacerRelativeX <= 6) {
      _spawnParticles(
        x: _runnerX(_lastWidth),
        y: 112,
        count: 10,
        upwardBias: 1.2,
      );
      _spawnCallout('🔥 OVERTAKE!', color: const Color(0xFFFFF176));
    }

    if (_boost > 0) {
      _boost = math.max(0.0, _boost - dt * 0.85);
    }

    if (_isJumping) {
      _jumpPhase += dt * 1.85;
      if (_jumpPhase >= 1.0) {
        _jumpPhase = 0;
        _isJumping = false;
        _spawnParticles(
          x: _runnerX(_lastWidth),
          y: 118,
          count: 8,
          upwardBias: 0.75,
        );
      }
    }

    if (_ripplePos != null) {
      _rippleProgress += dt * 1.8;
      if (_rippleProgress >= 1.0) {
        _ripplePos = null;
        _rippleProgress = 0;
      }
    }

    if (!_isDragging) {
      _dragOffsetX += (0.0 - _dragOffsetX) * math.min(1.0, dt * 6.5);
      _dragVelocityX *= math.pow(0.04, dt).toDouble();
    }

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 150 * dt;
    }

    for (var i = _callouts.length - 1; i >= 0; i--) {
      final c = _callouts[i];
      c.life -= dt;
      if (c.life <= 0) {
        _callouts.removeAt(i);
        continue;
      }
      c.y -= 28 * dt;
    }

    _repaintTick.value++;
  }

  double _runnerX(double width) {
    final safeMax = math.max(54.0, width - 48.0);
    final base = (width * 0.52).clamp(54.0, safeMax);
    final surge = math.sin(_horizonPhase * 0.5) * 6 + _boost * 22;
    final maxOffset = math.max(40.0, width * 0.30);
    final minBound = math.max(54.0, base - maxOffset).clamp(54.0, safeMax);
    final maxBound = math.min(safeMax, base + maxOffset).clamp(minBound, safeMax);
    return (base + surge + _dragOffsetX).clamp(minBound, maxBound);
  }

  void _spawnParticles({
    required double x,
    required double y,
    required int count,
    double upwardBias = 1.0,
  }) {
    for (var i = 0; i < count; i++) {
      final vx = -40 - _rng.nextDouble() * 105;
      final vy = (-35 - _rng.nextDouble() * 75) * upwardBias;
      _particles.add(
        _RunnerParticle(
          x: x + (_rng.nextDouble() - 0.5) * 14,
          y: y + (_rng.nextDouble() - 0.5) * 6,
          vx: vx,
          vy: vy,
          maxLife: 0.5 + _rng.nextDouble() * 0.35,
          radius: 1.8 + _rng.nextDouble() * 2.2,
          color: i.isEven ? Colors.white : const Color(0xFFFFE066),
        ),
      );
    }
  }

  void _spawnCallout(String text, {Color color = Colors.white}) {
    _callouts.add(
      _FloatingCallout(
        x: _runnerX(_lastWidth),
        y: 34,
        text: text,
        color: color,
      ),
    );
  }

  void _triggerBoostJump([Offset? tapPosition]) {
    if (_animationsDisabled) return;
    HapticFeedback.mediumImpact();
    _boost = 1.0;
    if (!_isJumping) {
      _isJumping = true;
      _jumpPhase = 0;
    }
    _ripplePos = tapPosition ?? Offset(_runnerX(_lastWidth), 96);
    _rippleProgress = 0;
    _spawnParticles(
      x: _runnerX(_lastWidth),
      y: 116,
      count: 11,
      upwardBias: 1.2,
    );
    _spawnCallout('⚡ TURBO!', color: const Color(0xFFFFF176));
    _repaintTick.value++;
  }

  void _handleTrackTap(TapDownDetails details) {
    _triggerBoostJump(details.localPosition);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animationsDisabled) return;
    _isDragging = true;
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_animationsDisabled) return;
    final limit = math.max(58.0, _lastWidth * 0.28);
    _dragOffsetX = (_dragOffsetX + details.delta.dx).clamp(-limit, limit);
    _dragVelocityX = (details.delta.dx * 30).clamp(-280.0, 280.0);
    if (details.delta.dx > 1.5) {
      _boost = math.min(1.0, _boost + 0.06);
    }
    _repaintTick.value++;
  }

  void _handleDragEnd(DragEndDetails details) {
    _isDragging = false;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF4D12), AppColors.primary, Color(0xFFFF834F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: _repaintTick,
        builder: (context, _, child) {
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ArenaBackdropPainter(
                    horizonPhase: _horizonPhase,
                    boost: _boost,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SafeArea(bottom: false, child: child!),
                  const SizedBox(height: 10),

                  // ── Panggung lintasan lari besar & interaktif ────────────
                  LayoutBuilder(
                    builder: (context, constraints) {
                      _lastWidth = constraints.maxWidth;
                      return GestureDetector(
                        key: const ValueKey('running-track-canvas'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: _handleTrackTap,
                        onHorizontalDragStart: _handleDragStart,
                        onHorizontalDragUpdate: _handleDragUpdate,
                        onHorizontalDragEnd: _handleDragEnd,
                        child: SizedBox(
                          width: double.infinity,
                          height: 138,
                          child: CustomPaint(
                            painter: _ProminentArenaPainter(
                              trackScroll: _trackScroll,
                              horizonPhase: _horizonPhase,
                              stridePhase: _stridePhase,
                              pacerStridePhase: _pacerStridePhase,
                              lean: _currentLean,
                              boost: _boost,
                              jumpHeight: _isJumping
                                  ? math.sin(_jumpPhase * math.pi) * 28.0
                                  : 0.0,
                              runnerX: _runnerX(constraints.maxWidth),
                              pacerX:
                                  _runnerX(constraints.maxWidth) +
                                  _pacerRelativeX,
                              ripplePos: _ripplePos,
                              rippleProgress: _rippleProgress,
                              particles: _particles,
                              callouts: _callouts,
                              lastMilestoneX: _lastMilestoneX,
                              onMilestoneCrossed: (mx, gy) {
                                if (!_animationsDisabled) {
                                  _spawnParticles(
                                    x: mx,
                                    y: gy,
                                    count: 5,
                                    upwardBias: 0.9,
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 28),
                ],
              ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _ArenaBackdropPainter extends CustomPainter {
  final double horizonPhase;
  final double boost;

  const _ArenaBackdropPainter({
    required this.horizonPhase,
    required this.boost,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pulse = 0.5 + 0.5 * math.sin(horizonPhase * 0.8);

    // Sorotan lingkaran stadion di sudut kanan atas
    canvas.drawCircle(
      Offset(w - 22, 26),
      72 + pulse * 10 + boost * 12,
      Paint()..color = Colors.white.withValues(alpha: 0.08 + pulse * 0.04),
    );
    canvas.drawCircle(
      Offset(w - 22, 26),
      118 - pulse * 8,
      Paint()..color = Colors.white.withValues(alpha: 0.04 + (1 - pulse) * 0.03),
    );

    // Garis angin bergerak di bagian atas header
    final streakSpecs = [
      (yFactor: 0.16, len: 54.0, speed: 58.0, phase: 0.12, alpha: 0.09),
      (yFactor: 0.28, len: 74.0, speed: 92.0, phase: 0.54, alpha: 0.11),
      (yFactor: 0.42, len: 42.0, speed: 68.0, phase: 0.83, alpha: 0.08),
    ];
    for (final s in streakSpecs) {
      final span = w + s.len * 2;
      final offset = (horizonPhase * s.speed + s.phase * span) % span;
      final x = w + s.len - offset;
      final y = h * s.yFactor;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + s.len * (1 + boost * 0.45), y),
        Paint()
          ..color = Colors.white.withValues(alpha: s.alpha + boost * 0.10)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArenaBackdropPainter oldDelegate) =>
      oldDelegate.horizonPhase != horizonPhase || oldDelegate.boost != boost;
}

class _ProminentArenaPainter extends CustomPainter {
  final double trackScroll;
  final double horizonPhase;
  final double stridePhase;
  final double pacerStridePhase;
  final double lean;
  final double boost;
  final double jumpHeight;
  final double runnerX;
  final double pacerX;
  final Offset? ripplePos;
  final double rippleProgress;
  final List<_RunnerParticle> particles;
  final List<_FloatingCallout> callouts;
  final Map<int, double> lastMilestoneX;
  final void Function(double x, double groundY) onMilestoneCrossed;

  static const _milestones = ['1K', '3K', '5K', '10K', '21K', '42K'];
  static final List<TextPainter> _milestonePainters = _milestones
      .map(
        (label) => TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      )
      .toList(growable: false);

  static final TextPainter _pacerLabelPainter = TextPainter(
    text: TextSpan(
      text: 'PACER',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.72),
        fontSize: 8.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static final TextPainter _bibPainter = TextPainter(
    text: const TextSpan(
      text: '01',
      style: TextStyle(
        color: AppColors.ink,
        fontSize: 6.8,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  const _ProminentArenaPainter({
    required this.trackScroll,
    required this.horizonPhase,
    required this.stridePhase,
    required this.pacerStridePhase,
    required this.lean,
    required this.boost,
    required this.jumpHeight,
    required this.runnerX,
    required this.pacerX,
    required this.ripplePos,
    required this.rippleProgress,
    required this.particles,
    required this.callouts,
    required this.lastMilestoneX,
    required this.onMilestoneCrossed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const trackTopY = 82.0;
    const lane2GroundY = 98.0;
    const laneDividerY = 104.0;
    const groundY = 122.0;
    const trackBottomY = 128.0;

    // 1. Siluet perbukitan & skyline kota paralaks di belakang lintasan
    _drawCityAndHills(canvas, w, trackTopY);

    // 2. Permukaan lintasan lari dua jalur
    final trackRect = Rect.fromLTRB(0, trackTopY, w, trackBottomY);
    canvas.drawRect(
      trackRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.black.withValues(alpha: 0.16),
            Colors.black.withValues(alpha: 0.24),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(trackRect),
    );

    // Garis batas atas dan bawah lintasan
    canvas.drawLine(
      Offset(0, trackTopY),
      Offset(w, trackTopY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.34)
        ..strokeWidth = 1.4,
    );
    canvas.drawLine(
      Offset(0, trackBottomY),
      Offset(w, trackBottomY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.62)
        ..strokeWidth = 2.0,
    );

    // 3. Garis putus-putus pembagi jalur
    const dashPeriod = 34.0;
    const dashLen = 18.0;
    final dashShift = trackScroll % dashPeriod;
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42 + boost * 0.25)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var x = -dashShift; x < w + dashPeriod; x += dashPeriod) {
      canvas.drawLine(
        Offset(x, laneDividerY),
        Offset(x + dashLen, laneDividerY),
        dashPaint,
      );
    }

    // 4. Chevron boost glowing (>>>) yang bergulir di jalur depan
    const boostPeriod = 220.0;
    final boostShift = trackScroll % boostPeriod;
    for (var bx = -boostShift; bx < w + boostPeriod; bx += boostPeriod) {
      _drawBoostPad(canvas, bx, (laneDividerY + trackBottomY) / 2);
    }

    // 5. Penanda jarak (1K .. 42K) & deteksi melintas gerbang
    final loopSpan = math.max(w + 180.0, 620.0);
    final slotGap = loopSpan / _milestones.length;
    for (var i = 0; i < _milestones.length; i++) {
      final rawX = (i * slotGap - trackScroll) % loopSpan;
      final x = rawX - 40;
      final prevX = lastMilestoneX[i];
      lastMilestoneX[i] = x;
      if (prevX != null && prevX > runnerX && x <= runnerX && prevX - x < 90) {
        onMilestoneCrossed(x, trackTopY);
      }
      if (x < -40 || x > w + 30) continue;

      final nearRunner = (x - runnerX).abs() < 32;
      canvas.drawLine(
        Offset(x, trackTopY - 14),
        Offset(x, trackTopY),
        Paint()
          ..color = nearRunner
              ? const Color(0xFFFFE066)
              : Colors.white.withValues(alpha: 0.55)
          ..strokeWidth = nearRunner ? 2.2 : 1.5,
      );

      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 3, trackTopY - 19, 26, 14),
        const Radius.circular(5),
      );
      canvas.drawRRect(
        pillRect,
        Paint()
          ..color = nearRunner
              ? const Color(0xFFFFE066).withValues(alpha: 0.36)
              : Colors.black.withValues(alpha: 0.22),
      );
      _milestonePainters[i].paint(canvas, Offset(x + 6, trackTopY - 18));
    }

    // 6. Riak sentuhan
    if (ripplePos != null) {
      final r = 10.0 + rippleProgress * 54.0;
      canvas.drawCircle(
        ripplePos!,
        r,
        Paint()
          ..color = const Color(
            0xFFFFE066,
          ).withValues(alpha: (1 - rippleProgress) * 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
    }

    // 7. Pelari Pacer di jalur belakang (jalur 2)
    if (pacerX > -30 && pacerX < w + 30) {
      _drawPacerRunner(canvas, pacerX, lane2GroundY);
    }

    // 8. Jejak lompatan & Pelari Utama yang menonjol di jalur depan
    _drawHeroRunner(canvas, runnerX, groundY);

    // 9. Partikel percikan / debu
    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.radius * (0.5 + 0.5 * alpha),
        Paint()..color = p.color.withValues(alpha: alpha * 0.92),
      );
    }

    // 10. Callout mengambang
    for (final c in callouts) {
      final alpha = (c.life / c.maxLife).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: c.text,
          style: TextStyle(
            color: c.color.withValues(alpha: alpha),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.35 * alpha),
                blurRadius: 4,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.x - tp.width / 2, c.y));
    }
  }

  void _drawCityAndHills(Canvas canvas, double w, double trackTopY) {
    // Gelombang bukit jauh
    final hillPath = Path()..moveTo(0, trackTopY);
    for (var i = 0; i <= 28; i++) {
      final t = i / 28;
      final x = t * w;
      final y =
          trackTopY -
          16 -
          math.sin(t * 2.5 * 2 * math.pi + horizonPhase * 0.55) * 9;
      hillPath.lineTo(x, y);
    }
    hillPath
      ..lineTo(w, trackTopY)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );

    // Siluet gedung & menara lampu stadion bergerak
    const blockPeriod = 132.0;
    final shift = (trackScroll * 0.22) % blockPeriod;
    final bPaint = Paint()..color = Colors.white.withValues(alpha: 0.11);
    for (var x = -shift; x < w + blockPeriod; x += blockPeriod) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 8, trackTopY - 28, 18, 28),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        bPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 32, trackTopY - 40, 22, 40),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        bPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 62, trackTopY - 22, 16, 22),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        bPaint,
      );
      // Tiang lampu stadion
      canvas.drawLine(
        Offset(x + 96, trackTopY - 44),
        Offset(x + 96, trackTopY),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.16)
          ..strokeWidth = 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 90, trackTopY - 48, 12, 5),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.24),
      );
    }
  }

  void _drawBoostPad(Canvas canvas, double x, double cy) {
    final p = Paint()
      ..color = const Color(0xFFFFE066).withValues(alpha: 0.34 + boost * 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 3; i++) {
      final ox = x + i * 7.0;
      final path = Path()
        ..moveTo(ox, cy - 4.5)
        ..lineTo(ox + 4.5, cy)
        ..lineTo(ox, cy + 4.5);
      canvas.drawPath(path, p);
    }
  }

  void _drawPacerRunner(Canvas canvas, double px, double groundY) {
    final bounce = -math.cos(2 * pacerStridePhase) * 1.8;
    final hipY = groundY - 24 + bounce;
    final hip = Offset(px, hipY);
    const leanP = 0.24;

    // Label kecil "PACER"
    _pacerLabelPainter.paint(canvas, Offset(px - 15, hipY - 38));

    // Bayangan pacer
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(px, groundY + 1),
        width: 18,
        height: 3.5,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    final shoulder = Offset(
      hip.dx + 14 * math.sin(leanP),
      hip.dy - 14 * math.cos(leanP),
    );
    final head = Offset(
      shoulder.dx + 6 * math.sin(leanP * 0.7),
      shoulder.dy - 6.5 * math.cos(leanP * 0.7),
    );

    final cBack = Colors.white.withValues(alpha: 0.34);
    final cFront = Colors.white.withValues(alpha: 0.54);
    _drawSimpleLimbLeg(canvas, hip, pacerStridePhase + math.pi, 11.5, cBack);
    _drawSimpleLimbArm(canvas, shoulder, pacerStridePhase, 8.8, cBack);
    canvas.drawLine(
      hip,
      shoulder,
      Paint()
        ..color = cFront
        ..strokeWidth = 5.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(head, 4.4, Paint()..color = cFront);
    _drawSimpleLimbLeg(canvas, hip, pacerStridePhase, 11.5, cFront);
    _drawSimpleLimbArm(canvas, shoulder, pacerStridePhase + math.pi, 8.8, cFront);
  }

  void _drawSimpleLimbLeg(
    Canvas canvas,
    Offset hip,
    double p,
    double segLen,
    Color color,
  ) {
    final thighAngle = 0.16 + 0.70 * math.sin(p);
    final kneeBend = 0.72 + 0.56 * math.sin(p + 1.1);
    final shinAngle = thighAngle - kneeBend;
    final knee = Offset(
      hip.dx + segLen * math.sin(thighAngle),
      hip.dy + segLen * math.cos(thighAngle),
    );
    final ankle = Offset(
      knee.dx + segLen * math.sin(shinAngle),
      knee.dy + segLen * math.cos(shinAngle),
    );
    canvas.drawLine(
      hip,
      knee,
      Paint()
        ..color = color
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      knee,
      ankle,
      Paint()
        ..color = color
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawSimpleLimbArm(
    Canvas canvas,
    Offset shoulder,
    double p,
    double segLen,
    Color color,
  ) {
    final upperAngle = -0.10 + 0.66 * math.sin(p);
    final forearmAngle = upperAngle + 1.28 + 0.25 * math.sin(p);
    final elbow = Offset(
      shoulder.dx + segLen * math.sin(upperAngle),
      shoulder.dy + segLen * math.cos(upperAngle),
    );
    final hand = Offset(
      elbow.dx + (segLen - 1) * math.sin(forearmAngle),
      elbow.dy + (segLen - 1) * math.cos(forearmAngle),
    );
    canvas.drawLine(
      shoulder,
      elbow,
      Paint()
        ..color = color
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      elbow,
      hand,
      Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawHeroRunner(Canvas canvas, double rx, double groundY) {
    final bounce = -math.cos(2 * stridePhase) * 2.8;
    final hipY = groundY - 37.5 + bounce - jumpHeight;
    final hip = Offset(rx, hipY);

    // Aura cahaya halus di belakang pelari saat boost / sprint
    if (boost > 0.1 || lean > 0.31) {
      canvas.drawCircle(
        Offset(rx, hipY - 10),
        28 + boost * 14,
        Paint()
          ..color = const Color(
            0xFFFFE066,
          ).withValues(alpha: 0.12 + boost * 0.18),
      );
    }

    // Bayangan pelari di trek
    final heightFactor = (1.0 - jumpHeight / 34.0).clamp(0.32, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(rx + 2, groundY + 1.5),
        width: (30 + bounce * 1.4) * heightFactor,
        height: 5.5 * heightFactor,
      ),
      Paint()
        ..color = Colors.black.withValues(
          alpha: (0.24 + bounce * 0.02) * heightFactor,
        ),
    );

    // Garis kecepatan dinamis di belakang pelari
    final streakSpecs = [
      (dy: -24.0, dx: -22.0, len: 22.0, alpha: 0.50),
      (dy: -12.0, dx: -28.0, len: 34.0, alpha: 0.65),
      (dy: -1.0, dx: -25.0, len: 28.0, alpha: 0.52),
      (dy: 12.0, dx: -20.0, len: 20.0, alpha: 0.42),
    ];
    for (var i = 0; i < streakSpecs.length; i++) {
      final s = streakSpecs[i];
      final flicker = 0.75 + 0.25 * math.sin(stridePhase * 2 + i * 1.4);
      final endX = rx + s.dx;
      final startX = endX - (s.len + boost * 28) * flicker;
      final y = hipY + s.dy;
      canvas.drawLine(
        Offset(startX, y),
        Offset(endX, y),
        Paint()
          ..color = (i == 1 && boost > 0.25
                  ? const Color(0xFFFFE066)
                  : Colors.white)
              .withValues(alpha: (s.alpha + boost * 0.28) * flicker)
          ..strokeWidth = 2.2 + boost * 0.8
          ..strokeCap = StrokeCap.round,
      );
    }

    const torsoLen = 22.5;
    final shoulder = Offset(
      hip.dx + torsoLen * math.sin(lean),
      hip.dy - torsoLen * math.cos(lean),
    );
    final headCenter = Offset(
      shoulder.dx + 8.5 * math.sin(lean * 0.7),
      shoulder.dy - 9.2 * math.cos(lean * 0.7),
    );

    // Anggota tubuh belakang (warna sedikit redup agar dimensi jelas)
    const backLimbColor = Color(0xBDFFE3D6);
    const backShoeColor = Color(0xFFE0B84C);
    _drawHeroLeg(
      canvas,
      hip,
      stridePhase + math.pi,
      backLimbColor,
      backShoeColor,
    );
    _drawHeroArm(canvas, shoulder, stridePhase, backLimbColor, AppColors.ink);

    // Ikat kepala / pita berkibar cepat di belakang kepala
    final ribbonWave = math.sin(2 * stridePhase) * (3.2 + boost * 2.2);
    final ribbonPath = Path()
      ..moveTo(headCenter.dx - 5.5, headCenter.dy - 1.5)
      ..quadraticBezierTo(
        headCenter.dx - 15.0,
        headCenter.dy - 4.0 + ribbonWave,
        headCenter.dx - 23.0 - boost * 8.0,
        headCenter.dy + 1.0 - ribbonWave * 0.7,
      );
    canvas.drawPath(
      ribbonPath,
      Paint()
        ..color = const Color(0xFFFFE066)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Badan (singlet putih + celana lari navy + nomor BIB 01)
    canvas.drawLine(
      hip,
      shoulder,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 9.5
        ..strokeCap = StrokeCap.round,
    );
    // Celana pendek navy di pinggul
    canvas.drawCircle(
      hip,
      5.8,
      Paint()..color = AppColors.ink,
    );
    // Nomor dada BIB mini di singlet
    final chestCenter = Offset.lerp(hip, shoulder, 0.56)!;
    canvas.save();
    canvas.translate(chestCenter.dx, chestCenter.dy);
    canvas.rotate(lean);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.5, -4.5, 11, 9),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFFE066),
    );
    _bibPainter.paint(canvas, const Offset(-3.2, -3.5));
    canvas.restore();

    // Kepala + topi lari sporty
    canvas.drawCircle(headCenter, 6.8, Paint()..color = Colors.white);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.rotate(lean * 0.45);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 7.0),
      math.pi * 0.95,
      math.pi * 1.15,
      true,
      Paint()..color = AppColors.ink,
    );
    // Visor topi mengarah ke depan
    canvas.drawLine(
      const Offset(4.5, -2.5),
      const Offset(11.5, -1.5),
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Anggota tubuh depan (putih cerah + sepatu kuning neon)
    _drawHeroLeg(
      canvas,
      hip,
      stridePhase,
      Colors.white,
      const Color(0xFFFFE066),
    );
    _drawHeroArm(
      canvas,
      shoulder,
      stridePhase + math.pi,
      Colors.white,
      const Color(0xFFFFE066),
    );
  }

  void _drawHeroLeg(
    Canvas canvas,
    Offset hip,
    double p,
    Color limbColor,
    Color shoeColor,
  ) {
    const thighLen = 17.5;
    const shinLen = 17.5;
    final thighAngle = 0.16 + 0.74 * math.sin(p);
    final kneeBend = 0.72 + 0.58 * math.sin(p + 1.1);
    final shinAngle = thighAngle - kneeBend;

    final knee = Offset(
      hip.dx + thighLen * math.sin(thighAngle),
      hip.dy + thighLen * math.cos(thighAngle),
    );
    final ankle = Offset(
      knee.dx + shinLen * math.sin(shinAngle),
      knee.dy + shinLen * math.cos(shinAngle),
    );
    final footAngle = shinAngle + 1.35;
    final toe = Offset(
      ankle.dx + 8.5 * math.sin(footAngle),
      ankle.dy + 8.5 * math.cos(footAngle),
    );

    // Paha (dengan aksen celana pendek di pangkal)
    final shortEnd = Offset.lerp(hip, knee, 0.38)!;
    canvas.drawLine(
      hip,
      knee,
      Paint()
        ..color = limbColor
        ..strokeWidth = 6.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      hip,
      shortEnd,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 6.6
        ..strokeCap = StrokeCap.round,
    );

    // Betis
    canvas.drawLine(
      knee,
      ankle,
      Paint()
        ..color = limbColor
        ..strokeWidth = 4.8
        ..strokeCap = StrokeCap.round,
    );

    // Sepatu lari kontras tinggi
    canvas.drawLine(
      ankle,
      toe,
      Paint()
        ..color = shoeColor
        ..strokeWidth = 5.4
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawHeroArm(
    Canvas canvas,
    Offset shoulder,
    double p,
    Color limbColor,
    Color bandColor,
  ) {
    const upperLen = 13.5;
    const forearmLen = 12.2;
    final upperAngle = -0.10 + 0.70 * math.sin(p);
    final elbowBend = 1.28 + 0.26 * math.sin(p);
    final forearmAngle = upperAngle + elbowBend;

    final elbow = Offset(
      shoulder.dx + upperLen * math.sin(upperAngle),
      shoulder.dy + upperLen * math.cos(upperAngle),
    );
    final hand = Offset(
      elbow.dx + forearmLen * math.sin(forearmAngle),
      elbow.dy + forearmLen * math.cos(forearmAngle),
    );

    canvas.drawLine(
      shoulder,
      elbow,
      Paint()
        ..color = limbColor
        ..strokeWidth = 4.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      elbow,
      hand,
      Paint()
        ..color = limbColor
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round,
    );
    // Sweatband di pergelangan tangan
    final wrist = Offset.lerp(elbow, hand, 0.78)!;
    canvas.drawCircle(wrist, 2.5, Paint()..color = bandColor);
  }

  @override
  bool shouldRepaint(covariant _ProminentArenaPainter oldDelegate) => true;
}
