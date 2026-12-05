import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

class _StageParticle {
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double maxLife;
  final double radius;
  final Color color;

  _StageParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.maxLife,
    required this.radius,
    required this.color,
  }) : life = maxLife;
}

class _StageCallout {
  double x;
  double y;
  double life;
  final double maxLife;
  final String text;
  final Color color;

  _StageCallout({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    this.maxLife = 0.85,
  }) : life = maxLife;
}

class _FootstepPulse {
  double x;
  double y;
  double progress;
  final double strength;

  _FootstepPulse({
    required this.x,
    required this.y,
    required this.strength,
  }) : progress = 0.0;
}

/// Panggung animasi lari interaktif dengan latar rumah & gedung perkotaan
/// serta lintasan lari melengkung yang responsif di bawah header halaman Events
/// (`EventsTab`).
///
/// Menggabungkan:
/// - **Latar rumah & gedung perkotaan paralaks**: deretan rumah beratap miring,
///   apartemen, gedung perkantoran berbayang 3D, dan pepohonan taman kota yang
///   bergerak lembut di belakang pelari.
/// - **Lintasan reaktif elastis**: pita lintasan tipis bertepi tegas dengan garis
///   pembagi jalur yang melentur/memantul secara elastis saat diketuk atau
///   ketika pelari mendarat, disertai gelombang energi & riak jejak langkah.
/// - **Interaktif langsung yang menonjol**: ketuk untuk lompat, *sprint boost*,
///   gelombang kejut ganda, percikan partikel, dan teks *callout*; geser
///   horizontal untuk memacu pelari, memunculkan sorotan kecepatan di jalan,
///   dan memiringkan lintasan secara 3D (`Matrix4`).
class EventsRaceStage extends StatefulWidget {
  final String? selectedCity;
  final bool searchFocused;
  final bool dark;

  const EventsRaceStage({
    super.key,
    required this.selectedCity,
    required this.searchFocused,
    required this.dark,
  });

  @override
  State<EventsRaceStage> createState() => _EventsRaceStageState();
}

class _EventsRaceStageState extends State<EventsRaceStage>
    with TickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _animationsDisabled = false;

  double _currentSpeed = 1.15;
  double _currentLean = 0.26;
  double _heroStride = 0.2;
  double _buddyAStride = 2.1;
  double _buddyBStride = 4.0;
  double _trackScroll = 0;
  double _horizonPhase = 0;

  double _buddyARelX = 52;
  double _buddyBRelX = -58;

  double _boost = 0;
  double _flash = 0;
  Offset _flashOrigin = const Offset(240, 62);
  double _jumpPhase = 0;
  bool _isJumping = false;
  double _dragOffsetX = 0;
  double _dragVelocityX = 0;
  double _tiltX = 0;
  double _tiltY = 0;
  bool _isDragging = false;
  Offset? _ripplePos;
  double _rippleProgress = 0;
  double _trackWaveProgress = 0;
  double _trackWaveOriginX = 180;
  bool _trackWaveActive = false;
  double _trackFlex = 0;
  double _trackFlexPhase = 0;
  double _trackFlexX = 180;
  double _dragParticleAccum = 0;
  double _lastWidth = 360;

  final List<_StageParticle> _particles = [];
  final List<_StageCallout> _callouts = [];
  final List<_FootstepPulse> _footsteps = [];
  final Map<int, double> _lastGateX = {};
  final math.Random _rng = math.Random(23);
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
  void didUpdateWidget(covariant EventsRaceStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_animationsDisabled) return;

    final cityChanged = oldWidget.selectedCity != widget.selectedCity;
    final searchActivated = !oldWidget.searchFocused && widget.searchFocused;

    if (cityChanged || searchActivated) {
      _boost = math.max(_boost, 0.90);
      _flash = math.max(_flash, 0.95);
      _tiltX = 0.075;
      final rx = _runnerX(_lastWidth);
      _flashOrigin = Offset(rx + 24, 52);
      _triggerTrackWave(rx);
      _triggerTrackFlex(rx, 0.7);
      _spawnBurst(x: rx, y: 90, count: 14);
      _spawnCallout(
        x: rx,
        y: 26,
        text: cityChanged ? '📍 LET\'S RUN!' : '⚡ SPRINT!',
      );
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

    final focusBonus = widget.searchFocused ? 0.25 : 0.0;
    final targetSpeed =
        (1.15 + _boost * 1.25 + focusBonus + _dragVelocityX * 0.0026).clamp(
          0.5,
          3.2,
        );
    final targetLean =
        (0.26 + _boost * 0.11 + focusBonus * 0.1 + _dragVelocityX * 0.0005)
            .clamp(0.08, 0.48);

    final blend = math.min(1.0, dt * 6.5);
    _currentSpeed += (targetSpeed - _currentSpeed) * blend;
    _currentLean += (targetLean - _currentLean) * blend;

    final prevHeroSin = math.sin(_heroStride);
    _heroStride =
        (_heroStride + dt * _currentSpeed * 2 * math.pi * 1.30) %
        (2 * math.pi * 1000);
    final nextHeroSin = math.sin(_heroStride);
    if (!_isJumping &&
        ((prevHeroSin < 0 && nextHeroSin >= 0) ||
            (prevHeroSin > 0 && nextHeroSin <= 0))) {
      final rx = _runnerX(_lastWidth);
      _footsteps.add(
        _FootstepPulse(
          x: rx,
          y: 96.0,
          strength: (0.45 + _boost * 0.55 + (_isDragging ? 0.25 : 0.0)).clamp(
            0.45,
            1.2,
          ),
        ),
      );
    }
    _buddyAStride =
        (_buddyAStride + dt * 1.06 * 2 * math.pi * 1.30) % (2 * math.pi * 1000);
    _buddyBStride =
        (_buddyBStride + dt * 1.18 * 2 * math.pi * 1.30) % (2 * math.pi * 1000);

    _trackScroll += dt * _currentSpeed * 142.0;
    _horizonPhase =
        (_horizonPhase + dt * _currentSpeed * 1.35) % (2 * math.pi * 1000);

    final prevBuddyARel = _buddyARelX;
    final targetBuddyA = 50.0 - _boost * 96.0 - _dragOffsetX * 0.72;
    final targetBuddyB =
        -56.0 -
        _boost * 48.0 -
        _dragOffsetX * 0.45 +
        math.sin(_horizonPhase * 0.7) * 14.0;
    _buddyARelX += (targetBuddyA - _buddyARelX) * math.min(1.0, dt * 2.6);
    _buddyBRelX += (targetBuddyB - _buddyBRelX) * math.min(1.0, dt * 2.2);

    if (prevBuddyARel > 6 && _buddyARelX <= 6) {
      final rx = _runnerX(_lastWidth);
      _triggerTrackWave(rx);
      _spawnBurst(x: rx, y: 90, count: 12);
      _spawnCallout(x: rx, y: 24, text: '🔥 SALIP!');
    }

    if (_boost > 0) _boost = math.max(0.0, _boost - dt * 0.72);
    if (_flash > 0) _flash = math.max(0.0, _flash - dt * 2.1);

    if (_isJumping) {
      _jumpPhase += dt * 1.85;
      if (_jumpPhase >= 1.0) {
        _jumpPhase = 0;
        _isJumping = false;
        final rx = _runnerX(_lastWidth);
        _ripplePos = Offset(rx, 94);
        _rippleProgress = 0;
        _triggerTrackWave(rx);
        _triggerTrackFlex(rx, 1.0);
        _spawnBurst(x: rx, y: 96, count: 14);
      }
    }

    if (_ripplePos != null) {
      _rippleProgress += dt * 1.55;
      if (_rippleProgress >= 1.0) {
        _ripplePos = null;
        _rippleProgress = 0;
      }
    }

    if (_trackWaveActive) {
      _trackWaveProgress += dt * 1.45;
      if (_trackWaveProgress >= 1.0) {
        _trackWaveActive = false;
        _trackWaveProgress = 0;
      }
    }

    if (_trackFlex > 0.005) {
      _trackFlex = math.max(0.0, _trackFlex - dt * 1.85);
      _trackFlexPhase += dt * 24.0;
    } else {
      _trackFlex = 0;
    }

    if (!_isDragging) {
      _dragOffsetX += (0.0 - _dragOffsetX) * math.min(1.0, dt * 6.5);
      _dragVelocityX *= math.pow(0.04, dt).toDouble();
    }

    // Kemiringan 3D responsif mengikuti tarikan, lompatan, & sprint
    final targetTiltY = (-_dragOffsetX / math.max(80.0, _lastWidth)) * 0.24;
    final targetTiltX = (_isJumping ? -0.08 : 0.0) + _boost * 0.085;
    _tiltY += (targetTiltY - _tiltY) * math.min(1.0, dt * 9.0);
    _tiltX += (targetTiltX - _tiltX) * math.min(1.0, dt * 9.0);

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 155 * dt;
    }

    for (var i = _footsteps.length - 1; i >= 0; i--) {
      final f = _footsteps[i];
      f.x -= dt * _currentSpeed * 115.0;
      f.progress += dt * 2.1;
      if (f.progress >= 1.0 || f.x < -30) {
        _footsteps.removeAt(i);
      }
    }

    for (var i = _callouts.length - 1; i >= 0; i--) {
      final c = _callouts[i];
      c.life -= dt;
      if (c.life <= 0) {
        _callouts.removeAt(i);
        continue;
      }
      c.y -= 24 * dt;
    }

    _repaintTick.value++;
  }

  double _runnerX(double width) {
    final safeMax = math.max(52.0, width - 46.0);
    final base = (width * 0.50).clamp(52.0, safeMax);
    final surge = math.sin(_horizonPhase * 0.45) * 6 + _boost * 20;
    final maxOffset = math.max(38.0, width * 0.28);
    final minBound = math.max(52.0, base - maxOffset).clamp(52.0, safeMax);
    final maxBound = math.min(safeMax, base + maxOffset).clamp(minBound, safeMax);
    return (base + surge + _dragOffsetX).clamp(minBound, maxBound);
  }

  void _triggerTrackWave(double originX) {
    _trackWaveOriginX = originX;
    _trackWaveProgress = 0;
    _trackWaveActive = true;
  }

  void _triggerTrackFlex(double originX, double amount) {
    _trackFlexX = originX;
    _trackFlex = math.max(_trackFlex, amount.clamp(0.0, 1.2));
    _trackFlexPhase = 0;
  }

  void _spawnCallout({
    required double x,
    required double y,
    required String text,
    Color? color,
  }) {
    _callouts.add(
      _StageCallout(
        x: x.clamp(48.0, math.max(48.0, _lastWidth - 48.0)),
        y: y,
        text: text,
        color: color ?? (widget.dark ? const Color(0xFFFFE066) : AppColors.primary),
      ),
    );
  }

  void _spawnBurst({
    required double x,
    required double y,
    required int count,
  }) {
    for (var i = 0; i < count; i++) {
      final vx = (i % 4 == 0 ? 25 : -45) - _rng.nextDouble() * 120;
      final vy = -45 - _rng.nextDouble() * 88;
      _particles.add(
        _StageParticle(
          x: x + (_rng.nextDouble() - 0.5) * 18,
          y: y + (_rng.nextDouble() - 0.5) * 8,
          vx: vx,
          vy: vy,
          maxLife: 0.55 + _rng.nextDouble() * 0.36,
          radius: 2.1 + _rng.nextDouble() * 2.4,
          color: switch (i % 3) {
            0 => widget.dark ? Colors.white : AppColors.primary,
            1 =>
              widget.dark ? const Color(0xFFFFE066) : const Color(0xFFF59E0B),
            _ =>
              widget.dark ? const Color(0xFF99F6E4) : const Color(0xFF0D9488),
          },
        ),
      );
    }
  }

  void _handleTap(TapDownDetails details) {
    if (_animationsDisabled) return;
    HapticFeedback.mediumImpact();
    _boost = 1.0;
    _flash = 1.0;
    _flashOrigin = details.localPosition;
    if (!_isJumping) {
      _isJumping = true;
      _jumpPhase = 0;
    }
    _ripplePos = details.localPosition;
    _rippleProgress = 0;
    _triggerTrackWave(details.localPosition.dx);
    _triggerTrackFlex(details.localPosition.dx, 1.0);
    final rx = _runnerX(_lastWidth);
    _spawnBurst(x: rx, y: 92, count: 18);
    _spawnBurst(x: details.localPosition.dx, y: 84, count: 10);
    _spawnCallout(x: details.localPosition.dx, y: 26, text: '⚡ SPRINT!');
    _repaintTick.value++;
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animationsDisabled) return;
    _isDragging = true;
    _dragParticleAccum = 0;
    _triggerTrackWave(details.localPosition.dx);
    _triggerTrackFlex(details.localPosition.dx, 0.55);
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_animationsDisabled) return;
    final limit = math.max(54.0, _lastWidth * 0.28);
    _dragOffsetX = (_dragOffsetX + details.delta.dx).clamp(-limit, limit);
    _dragVelocityX = (details.delta.dx * 34).clamp(-320.0, 320.0);
    if (details.delta.dx.abs() > 1.2) {
      final gain = details.delta.dx > 0 ? 0.085 : 0.045;
      _boost = math.min(1.0, _boost + gain);
      _dragParticleAccum += details.delta.dx.abs();
      if (_dragParticleAccum >= 12.0) {
        _dragParticleAccum = 0;
        final rx = _runnerX(_lastWidth);
        _triggerTrackFlex(rx, 0.35);
        _spawnBurst(x: rx - 8, y: 94, count: 5);
      }
    }
    _repaintTick.value++;
  }

  void _handleDragEnd(DragEndDetails details) {
    _isDragging = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _lastWidth = constraints.maxWidth;
        return ValueListenableBuilder<int>(
          valueListenable: _repaintTick,
          builder: (context, _, __) {
            final transform = Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateX(_tiltX)
              ..rotateY(_tiltY);

            return Transform(
              alignment: Alignment.center,
              transform: transform,
              child: GestureDetector(
                key: const ValueKey('events-race-stage'),
                behavior: HitTestBehavior.opaque,
                onTapDown: _handleTap,
                onHorizontalDragStart: _handleDragStart,
                onHorizontalDragUpdate: _handleDragUpdate,
                onHorizontalDragEnd: _handleDragEnd,
                child: SizedBox(
                  width: double.infinity,
                  height: 112,
                  child: CustomPaint(
                    painter: _EventsRaceStage3DPainter(
                      dark: widget.dark,
                      trackScroll: _trackScroll,
                      heroStride: _heroStride,
                      buddyAStride: _buddyAStride,
                      buddyBStride: _buddyBStride,
                      lean: _currentLean,
                      boost: _boost,
                      flash: _flash,
                      flashOrigin: _flashOrigin,
                      jumpHeight: _isJumping
                          ? math.sin(_jumpPhase * math.pi) * 16.0
                          : 0.0,
                      runnerX: _runnerX(constraints.maxWidth),
                      buddyAX: _runnerX(constraints.maxWidth) + _buddyARelX,
                      buddyBX: _runnerX(constraints.maxWidth) + _buddyBRelX,
                      ripplePos: _ripplePos,
                      rippleProgress: _rippleProgress,
                      trackWaveActive: _trackWaveActive,
                      trackWaveProgress: _trackWaveProgress,
                      trackWaveOriginX: _trackWaveOriginX,
                      trackFlex: _trackFlex,
                      trackFlexPhase: _trackFlexPhase,
                      trackFlexX: _trackFlexX,
                      isDragging: _isDragging,
                      particles: _particles,
                      footsteps: _footsteps,
                      callouts: _callouts,
                      lastGateX: _lastGateX,
                      onDistanceGateCrossed: (gx, gy, distKm) {
                        if (!_animationsDisabled) {
                          _flash = math.max(_flash, 0.86);
                          _flashOrigin = Offset(gx + 10, gy - 14);
                          _triggerTrackWave(gx);
                          _spawnBurst(x: gx, y: gy, count: 8);
                          _spawnCallout(x: gx + 14, y: 28, text: '${distKm}K!');
                        }
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _EventsRaceStage3DPainter extends CustomPainter {
  final bool dark;
  final double trackScroll;
  final double heroStride;
  final double buddyAStride;
  final double buddyBStride;
  final double lean;
  final double boost;
  final double flash;
  final Offset flashOrigin;
  final double jumpHeight;
  final double runnerX;
  final double buddyAX;
  final double buddyBX;
  final Offset? ripplePos;
  final double rippleProgress;
  final bool trackWaveActive;
  final double trackWaveProgress;
  final double trackWaveOriginX;
  final double trackFlex;
  final double trackFlexPhase;
  final double trackFlexX;
  final bool isDragging;
  final List<_StageParticle> particles;
  final List<_FootstepPulse> footsteps;
  final List<_StageCallout> callouts;
  final Map<int, double> lastGateX;
  final void Function(double x, double y, int distKm) onDistanceGateCrossed;

  static const _distances = [3, 5, 10, 21, 42];
  static final List<TextPainter> _distPaintersLight = _distances
      .map(
        (d) => TextPainter(
          text: TextSpan(
            text: '${d}K',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 9.0,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      )
      .toList(growable: false);
  static final List<TextPainter> _distPaintersLightText = _distances
      .map(
        (d) => TextPainter(
          text: TextSpan(
            text: '${d}K',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.95),
              fontSize: 9.0,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
      )
      .toList(growable: false);

  static final TextPainter _bibPainter = TextPainter(
    text: const TextSpan(
      text: '01',
      style: TextStyle(
        color: AppColors.ink,
        fontSize: 6.4,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  const _EventsRaceStage3DPainter({
    required this.dark,
    required this.trackScroll,
    required this.heroStride,
    required this.buddyAStride,
    required this.buddyBStride,
    required this.lean,
    required this.boost,
    required this.flash,
    required this.flashOrigin,
    required this.jumpHeight,
    required this.runnerX,
    required this.buddyAX,
    required this.buddyBX,
    required this.ripplePos,
    required this.rippleProgress,
    required this.trackWaveActive,
    required this.trackWaveProgress,
    required this.trackWaveOriginX,
    required this.trackFlex,
    required this.trackFlexPhase,
    required this.trackFlexX,
    required this.isDragging,
    required this.particles,
    required this.footsteps,
    required this.callouts,
    required this.lastGateX,
    required this.onDistanceGateCrossed,
  });

  double _arcOffset(double x, double w) {
    final norm = ((x / w) - 0.5) * 2.0; // -1..1
    final arc = (1.0 - norm * norm) * -2.6;
    if (trackFlex <= 0.005) return arc;
    final dx = x - trackFlexX;
    final falloff = math.exp(-(dx * dx) / (2 * 64.0 * 64.0));
    final spring = math.cos(trackFlexPhase) * trackFlex * 5.2;
    return arc + spring * falloff;
  }

  Path _buildTrackCurve(double baseY, double w) {
    final p = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final x = (i / steps) * w;
      final y = baseY + _arcOffset(x, w);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    return p;
  }

  void _drawUrbanSkyline(Canvas canvas, Size size, double trackTopY) {
    final w = size.width;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, trackTopY + 14));

    const period = 204.0;
    final shift = (trackScroll * 0.28) % period;

    final towerFront = Paint()
      ..color = dark ? const Color(0xFF1E222B) : const Color(0xFFDCE3EE);
    final towerSide = Paint()
      ..color = dark ? const Color(0xFF14171E) : const Color(0xFFC8D2E2);
    final midFront = Paint()
      ..color = dark ? const Color(0xFF272C38) : const Color(0xFFE7ECF4);
    final midSide = Paint()
      ..color = dark ? const Color(0xFF1B1F28) : const Color(0xFFD2DBE8);

    final houseWall = Paint()
      ..color = dark ? const Color(0xFF2A2F3B) : Colors.white;
    final houseSide = Paint()
      ..color = dark ? const Color(0xFF1E222C) : const Color(0xFFE2E8F0);
    final houseOutline = Paint()
      ..color = dark
          ? Colors.white.withValues(alpha: 0.08)
          : AppColors.ink.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final warmRoof = Paint()
      ..color = dark
          ? AppColors.primary.withValues(alpha: 0.58)
          : AppColors.primary.withValues(alpha: 0.52);
    final slateRoof = Paint()
      ..color = dark ? const Color(0xFF475569) : const Color(0xFF64748B);
    final doorPaint = Paint()
      ..color = dark ? const Color(0xFF111318) : const Color(0xFF94A3B8);

    final windowAlpha = (dark ? 0.62 : 0.72) + boost * 0.26;
    final litWindow = Paint()
      ..color = (dark ? const Color(0xFFFFD54F) : const Color(0xFFFBBF24))
          .withValues(alpha: windowAlpha.clamp(0.0, 1.0));
    final coolWindow = Paint()
      ..color = (dark ? const Color(0xFF38BDF8) : const Color(0xFF94A3B8))
          .withValues(alpha: dark ? 0.35 + boost * 0.25 : 0.40);

    final treeBack = Paint()
      ..color = dark
          ? const Color(0xFF065F46).withValues(alpha: 0.75)
          : const Color(0xFF34D399).withValues(alpha: 0.45);
    final treeFront = Paint()
      ..color = dark
          ? const Color(0xFF047857).withValues(alpha: 0.85)
          : const Color(0xFF10B981).withValues(alpha: 0.52);

    for (var x = -shift - period; x < w + period; x += period) {
      // 1. Gedung perkantoran tinggi (belakang kiri)
      final b1Base = trackTopY + _arcOffset((x + 22).clamp(0.0, w), w) + 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 8, b1Base - 42, 22, 42),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(2),
        ),
        towerFront,
      );
      canvas.drawRect(Rect.fromLTWH(x + 30, b1Base - 39, 5, 39), towerSide);
      // Antena gedung tinggi
      canvas.drawLine(
        Offset(x + 19, b1Base - 48),
        Offset(x + 19, b1Base - 42),
        Paint()
          ..color = dark
              ? Colors.white.withValues(alpha: 0.25)
              : AppColors.ink.withValues(alpha: 0.22)
          ..strokeWidth = 1.2,
      );
      for (var row = 0; row < 4; row++) {
        for (var col = 0; col < 2; col++) {
          canvas.drawRect(
            Rect.fromLTWH(x + 12 + col * 8, b1Base - 36 + row * 7.5, 4.5, 4),
            (row + col).isEven ? litWindow : coolWindow,
          );
        }
      }

      // 2. Rumah perkotaan 1 (atap pelana oranye)
      final h1Base = trackTopY + _arcOffset((x + 52).clamp(0.0, w), w) + 2;
      final h1Rect = Rect.fromLTWH(x + 41, h1Base - 16, 20, 16);
      canvas.drawRect(h1Rect, houseWall);
      canvas.drawRect(Rect.fromLTWH(x + 61, h1Base - 15, 4, 15), houseSide);
      if (!dark) canvas.drawRect(h1Rect, houseOutline);
      // Cerobong & atap segitiga
      canvas.drawRect(Rect.fromLTWH(x + 54, h1Base - 25, 3.5, 6), slateRoof);
      final roof1 = Path()
        ..moveTo(x + 38.5, h1Base - 15.5)
        ..lineTo(x + 51, h1Base - 25.5)
        ..lineTo(x + 64.5, h1Base - 15.5)
        ..close();
      canvas.drawPath(roof1, warmRoof);
      // Jendela & pintu rumah 1
      canvas.drawRect(Rect.fromLTWH(x + 44.5, h1Base - 11.5, 5, 4.5), litWindow);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 52.5, h1Base - 9, 4.5, 9),
          topLeft: const Radius.circular(1.5),
          topRight: const Radius.circular(1.5),
        ),
        doorPaint,
      );

      // 3. Pohon taman kota di antara rumah & apartemen
      final t1Base = trackTopY + _arcOffset((x + 74).clamp(0.0, w), w) + 2;
      canvas.drawCircle(Offset(x + 73, t1Base - 10), 7.5, treeBack);
      canvas.drawCircle(Offset(x + 79, t1Base - 7.5), 5.5, treeFront);

      // 4. Gedung apartemen bertingkat (kanan tengah)
      final b2Base = trackTopY + _arcOffset((x + 104).clamp(0.0, w), w) + 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 90, b2Base - 31, 20, 31),
          topLeft: const Radius.circular(2.5),
          topRight: const Radius.circular(2.5),
        ),
        midFront,
      );
      canvas.drawRect(Rect.fromLTWH(x + 110, b2Base - 28, 4.5, 28), midSide);
      canvas.drawRect(Rect.fromLTWH(x + 93, b2Base - 35, 13, 4), towerSide);
      for (var row = 0; row < 3; row++) {
        for (var col = 0; col < 2; col++) {
          canvas.drawRect(
            Rect.fromLTWH(x + 94 + col * 7.5, b2Base - 26 + row * 7.5, 4.5, 4),
            (row == 1 && col == 0) ? coolWindow : litWindow,
          );
        }
      }

      // 5. Menara modern ramping (belakang kanan)
      final b3Base = trackTopY + _arcOffset((x + 132).clamp(0.0, w), w) + 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 122, b3Base - 38, 17, 38),
          topLeft: const Radius.circular(2.5),
          topRight: const Radius.circular(2.5),
        ),
        towerFront,
      );
      canvas.drawRect(Rect.fromLTWH(x + 139, b3Base - 35, 4.5, 35), towerSide);
      for (var row = 0; row < 4; row++) {
        canvas.drawRect(
          Rect.fromLTWH(x + 125.5, b3Base - 33 + row * 7.2, 10, 3.2),
          row.isOdd ? litWindow : coolWindow,
        );
      }

      // 6. Rumah perkotaan 2 (atap slate) + pohon kecil
      final h2Base = trackTopY + _arcOffset((x + 162).clamp(0.0, w), w) + 2;
      final h2Rect = Rect.fromLTWH(x + 152, h2Base - 14.5, 18, 14.5);
      canvas.drawRect(h2Rect, houseWall);
      canvas.drawRect(Rect.fromLTWH(x + 170, h2Base - 13.5, 3.5, 13.5), houseSide);
      if (!dark) canvas.drawRect(h2Rect, houseOutline);
      final roof2 = Path()
        ..moveTo(x + 149.5, h2Base - 14)
        ..lineTo(x + 161, h2Base - 23)
        ..lineTo(x + 173, h2Base - 14)
        ..close();
      canvas.drawPath(roof2, slateRoof);
      canvas.drawRect(Rect.fromLTWH(x + 155, h2Base - 10, 4.5, 4), litWindow);
      canvas.drawRect(Rect.fromLTWH(x + 162.5, h2Base - 8.5, 4, 8.5), doorPaint);

      final t2Base = trackTopY + _arcOffset((x + 186).clamp(0.0, w), w) + 2;
      canvas.drawCircle(Offset(x + 184, t2Base - 8.5), 6.5, treeBack);
      canvas.drawCircle(Offset(x + 190, t2Base - 6.5), 5.0, treeFront);
    }

    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const trackTopY = 54.0;
    const lane2GroundY = 70.0;
    const laneDividerY = 78.0;
    const groundY = 96.0;
    const trackBottomY = 104.0;

    // 0. Latar rumah & gedung perkotaan paralaks di belakang lintasan
    _drawUrbanSkyline(canvas, size, trackTopY);

    final activeHighlight = (boost * 0.85 + (isDragging ? 0.45 : 0.0)).clamp(
      0.0,
      1.0,
    );
    final accentLineColor = dark ? const Color(0xFFFFE066) : AppColors.primary;

    // 1. Pita lintasan transparan halus + garis melengkung elastis yang menonjol
    final ribbonPath = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final x = (i / steps) * w;
      final y = trackTopY + _arcOffset(x, w);
      if (i == 0) {
        ribbonPath.moveTo(x, y);
      } else {
        ribbonPath.lineTo(x, y);
      }
    }
    for (var i = steps; i >= 0; i--) {
      final x = (i / steps) * w;
      final y = trackBottomY + _arcOffset(x, w);
      ribbonPath.lineTo(x, y);
    }
    ribbonPath.close();

    // Isi pita lintasan ringan & sorotan cahaya mengikuti pelari saat interaksi
    canvas.drawPath(
      ribbonPath,
      Paint()
        ..color = (dark ? Colors.white : AppColors.primary).withValues(
          alpha: (dark ? 0.05 : 0.055) + activeHighlight * 0.11,
        ),
    );
    if (activeHighlight > 0.05 || trackWaveActive) {
      final focusX = trackWaveActive ? trackWaveOriginX : runnerX;
      final spotRect = Rect.fromLTWH(
        0,
        trackTopY - 8,
        w,
        trackBottomY - trackTopY + 16,
      );
      canvas.drawPath(
        ribbonPath,
        Paint()
          ..shader = RadialGradient(
            center: Alignment((focusX / math.max(1.0, w)) * 2 - 1, 0),
            radius: 0.75 + activeHighlight * 0.55,
            colors: [
              accentLineColor.withValues(
                alpha: 0.28 * math.max(activeHighlight, 1 - trackWaveProgress),
              ),
              accentLineColor.withValues(alpha: 0.0),
            ],
          ).createShader(spotRect),
      );
    }

    final topBorder = _buildTrackCurve(trackTopY, w);
    final midLine = _buildTrackCurve(laneDividerY, w);
    final bottomBorder = _buildTrackCurve(trackBottomY, w);

    final topBaseColor = dark
        ? Colors.white.withValues(alpha: 0.28)
        : AppColors.ink.withValues(alpha: 0.20);
    final bottomBaseColor = dark
        ? Colors.white.withValues(alpha: 0.40)
        : AppColors.ink.withValues(alpha: 0.28);

    canvas.drawPath(
      topBorder,
      Paint()
        ..color = Color.lerp(
          topBaseColor,
          accentLineColor.withValues(alpha: 0.78),
          activeHighlight,
        )!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + activeHighlight * 1.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawPath(
      bottomBorder,
      Paint()
        ..color = Color.lerp(
          bottomBaseColor,
          accentLineColor.withValues(alpha: 0.92),
          activeHighlight,
        )!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1 + activeHighlight * 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Gelombang energi menyapu sepanjang jalur lintasan saat ketuk / geser
    if (trackWaveActive) {
      final waveFade = (1.0 - trackWaveProgress).clamp(0.0, 1.0);
      final waveRadius = 28.0 + trackWaveProgress * (w * 0.92);
      final waveCenter = trackWaveOriginX.clamp(0.0, w);
      final waveRect = Rect.fromLTWH(
        0,
        trackTopY - 8,
        w,
        trackBottomY - trackTopY + 16,
      );
      final waveShader = RadialGradient(
        center: Alignment((waveCenter / math.max(1.0, w)) * 2 - 1, 0),
        radius: (waveRadius / math.max(1.0, w)).clamp(0.08, 1.45),
        colors: [
          accentLineColor.withValues(alpha: 0.0),
          accentLineColor.withValues(alpha: 0.95 * waveFade),
          const Color(0xFFFFD54F).withValues(alpha: 0.80 * waveFade),
          accentLineColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.55, 0.84, 1.0],
      ).createShader(waveRect);

      final wavePaint = Paint()
        ..shader = waveShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * waveFade + 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(topBorder, wavePaint);
      canvas.drawPath(bottomBorder, wavePaint);
      canvas.drawPath(midLine, wavePaint..strokeWidth = 2.6 * waveFade + 0.9);
    }

    // Garis putus-putus pembagi jalur mengikuti lengkungan & lenturan lintasan
    const dashPeriod = 34.0;
    final dashShift = trackScroll % dashPeriod;
    final dashPaint = Paint()
      ..color = (dark ? Colors.white : AppColors.primary).withValues(
        alpha: (dark ? 0.44 : 0.46) + boost * 0.44 + (isDragging ? 0.16 : 0.0),
      )
      ..strokeWidth = 2.0 + boost * 1.2
      ..strokeCap = StrokeCap.round;
    for (var x = -dashShift; x < w + dashPeriod; x += dashPeriod) {
      final startX = x.clamp(0.0, w);
      final endX = (x + 17 + boost * 8).clamp(0.0, w);
      if (endX <= startX) continue;
      final y1 = laneDividerY + _arcOffset(startX, w);
      final y2 = laneDividerY + _arcOffset(endX, w);
      canvas.drawLine(Offset(startX, y1), Offset(endX, y2), dashPaint);
    }

    // Garis kecepatan di permukaan jalan saat boost / geser
    if (activeHighlight > 0.12) {
      const roadStreakPeriod = 72.0;
      final streakShift = (trackScroll * 1.65) % roadStreakPeriod;
      final streakPaint = Paint()
        ..color = accentLineColor.withValues(alpha: 0.30 * activeHighlight)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (var sx = -streakShift;
          sx < w + roadStreakPeriod;
          sx += roadStreakPeriod) {
        final x1 = sx.clamp(0.0, w);
        final x2 = (sx + 24 + boost * 16).clamp(0.0, w);
        if (x2 <= x1) continue;
        canvas.drawLine(
          Offset(x1, lane2GroundY - 2 + _arcOffset(x1, w)),
          Offset(x2, lane2GroundY - 2 + _arcOffset(x2, w)),
          streakPaint,
        );
        canvas.drawLine(
          Offset(x1, groundY - 4 + _arcOffset(x1, w)),
          Offset(x2, groundY - 4 + _arcOffset(x2, w)),
          streakPaint,
        );
      }
    }

    // Chevron arah lari di jalur depan
    const boostPeriod = 175.0;
    final boostShift = trackScroll % boostPeriod;
    for (var bx = -boostShift; bx < w + boostPeriod; bx += boostPeriod) {
      if (bx < -24 || bx > w + 10) continue;
      _drawBoostChevron(
        canvas,
        bx,
        (laneDividerY + trackBottomY) / 2 + _arcOffset(bx, w),
      );
    }

    // Riak langkah kaki langsung di permukaan jalan
    for (final f in footsteps) {
      final fade = (1.0 - f.progress).clamp(0.0, 1.0);
      final fy = f.y + _arcOffset(f.x, w);
      final rx = (8.0 + f.progress * 18.0) * f.strength;
      final ry = (2.4 + f.progress * 4.5) * f.strength;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(f.x, fy), width: rx * 2, height: ry * 2),
        Paint()
          ..color = accentLineColor.withValues(alpha: fade * 0.42 * f.strength)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * fade + 0.6,
      );
    }

    // 2. Penanda jarak 3K–42K di tepi lintasan
    final loopSpan = math.max(w + 170.0, 560.0);
    final slotGap = loopSpan / _distances.length;
    for (var i = 0; i < _distances.length; i++) {
      final rawX = (i * slotGap - trackScroll) % loopSpan;
      final x = rawX - 40;
      final prevX = lastGateX[i];
      lastGateX[i] = x;
      if (prevX != null &&
          prevX > runnerX &&
          x <= runnerX &&
          prevX - x < 90) {
        onDistanceGateCrossed(x, trackTopY, _distances[i]);
      }
      if (x < -40 || x > w + 30) continue;

      final nearRunner = (x - runnerX).abs() < 30;
      final gateBaseY = trackTopY + _arcOffset(x, w);

      // Tiang penanda jarak
      canvas.drawLine(
        Offset(x, gateBaseY - 17),
        Offset(x, gateBaseY + 1),
        Paint()
          ..color = nearRunner
              ? AppColors.primary
              : (dark
                  ? Colors.white.withValues(alpha: 0.42)
                  : AppColors.ink.withValues(alpha: 0.28))
          ..strokeWidth = nearRunner ? 2.1 : 1.5
          ..strokeCap = StrokeCap.round,
      );
      // Kartu penanda jarak 3K–42K
      final badgeRect = Rect.fromLTWH(x + 3, gateBaseY - 21, 24, 14);
      final badgeRRect = RRect.fromRectAndRadius(
        badgeRect,
        const Radius.circular(5),
      );
      canvas.drawRRect(
        badgeRRect,
        Paint()
          ..color = nearRunner
              ? AppColors.primary
              : (dark ? AppColors.darkSurface : Colors.white),
      );
      if (!nearRunner) {
        canvas.drawRRect(
          badgeRRect,
          Paint()
            ..color = dark ? AppColors.darkLine : AppColors.line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }
      final painter = (nearRunner || dark)
          ? _distPaintersLightText[i]
          : _distPaintersLight[i];
      painter.paint(canvas, Offset(x + 6.5, gateBaseY - 19.5));
    }

    // 3. Kilatan cahaya
    if (flash > 0.05) {
      _drawCameraFlash(canvas, flashOrigin, flash);
    }

    // 4. Riak kejut ganda saat ketuk / mendarat
    if (ripplePos != null) {
      final r1 = 12.0 + rippleProgress * 62.0;
      final rippleColor = dark ? const Color(0xFFFFE066) : AppColors.primary;
      canvas.drawCircle(
        ripplePos!,
        r1,
        Paint()
          ..color = rippleColor.withValues(alpha: (1 - rippleProgress) * 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1 - rippleProgress) * 2.6 + 1.2,
      );
      if (rippleProgress > 0.14) {
        final p2 = ((rippleProgress - 0.14) / 0.86).clamp(0.0, 1.0);
        final r2 = 8.0 + p2 * 44.0;
        canvas.drawCircle(
          ripplePos!,
          r2,
          Paint()
            ..color = const Color(0xFFFFD54F).withValues(alpha: (1 - p2) * 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }

    // 5. Pelari rombongan di jalur belakang
    if (buddyBX > -30 && buddyBX < w + 30) {
      _drawPackRunner(
        canvas,
        buddyBX,
        lane2GroundY + _arcOffset(buddyBX, w),
        buddyBStride,
        dark ? const Color(0xFF99F6E4) : const Color(0xFF0D9488),
      );
    }
    if (buddyAX > -30 && buddyAX < w + 30) {
      _drawPackRunner(
        canvas,
        buddyAX,
        lane2GroundY + _arcOffset(buddyAX, w),
        buddyAStride,
        dark ? const Color(0xFFFFE082) : const Color(0xFF0284C7),
      );
    }

    // 6. Pelari utama 3D di jalur depan
    _drawHeroRunner(canvas, runnerX, groundY + _arcOffset(runnerX, w));

    // 7. Partikel percikan
    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.radius * (0.5 + 0.5 * alpha),
        Paint()..color = p.color.withValues(alpha: alpha * 0.92),
      );
    }

    // 8. Teks callout interaktif (SPRINT!, SALIP!, 5K!, dll)
    for (final c in callouts) {
      final alpha = (c.life / c.maxLife).clamp(0.0, 1.0);
      final textColor = dark ? AppColors.ink : Colors.white;
      final tp = TextPainter(
        text: TextSpan(
          text: c.text,
          style: TextStyle(
            color: textColor.withValues(alpha: alpha),
            fontSize: 9.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.3,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pillRect = Rect.fromCenter(
        center: Offset(c.x, c.y),
        width: tp.width + 12,
        height: tp.height + 6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(8)),
        Paint()..color = c.color.withValues(alpha: alpha * 0.92),
      );
      tp.paint(canvas, Offset(c.x - tp.width / 2, c.y - tp.height / 2));
    }
  }

  void _drawBoostChevron(Canvas canvas, double x, double cy) {
    final activeBoost = boost > 0.1 || isDragging;
    final p = Paint()
      ..color = (dark ? const Color(0xFFFFE066) : AppColors.primary).withValues(
        alpha: (dark ? 0.44 : 0.40) + boost * 0.52 + (isDragging ? 0.18 : 0.0),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = activeBoost ? 2.2 : 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final count = boost > 0.25 ? 4 : 3;
    for (var i = 0; i < count; i++) {
      final ox = x + i * 6.5;
      final size = activeBoost ? 4.3 : 3.6;
      final path = Path()
        ..moveTo(ox, cy - size)
        ..lineTo(ox + size + 0.4, cy)
        ..lineTo(ox, cy + size);
      canvas.drawPath(path, p);
    }
  }

  void _drawCameraFlash(Canvas canvas, Offset center, double intensity) {
    final r = 13.0 + (1 - intensity) * 26.0;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = (dark ? Colors.white : AppColors.primary).withValues(
          alpha: intensity * (dark ? 0.34 : 0.22),
        ),
    );
    final starPaint = Paint()
      ..color = (dark ? const Color(0xFFFFF59D) : const Color(0xFFF59E0B))
          .withValues(alpha: intensity * 0.95)
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    final ray = 9.0 + intensity * 12.0;
    final diag = ray * 0.62;
    canvas.drawLine(
      Offset(center.dx - ray, center.dy),
      Offset(center.dx + ray, center.dy),
      starPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - ray),
      Offset(center.dx, center.dy + ray),
      starPaint,
    );
    canvas.drawLine(
      Offset(center.dx - diag, center.dy - diag),
      Offset(center.dx + diag, center.dy + diag),
      starPaint..strokeWidth = 1.4,
    );
    canvas.drawLine(
      Offset(center.dx - diag, center.dy + diag),
      Offset(center.dx + diag, center.dy - diag),
      starPaint,
    );
  }

  void _drawPackRunner(
    Canvas canvas,
    double px,
    double groundY,
    double phase,
    Color accentColor,
  ) {
    final bounce = -math.cos(2 * phase) * 1.7;
    final hipY = groundY - 21 + bounce;
    final hip = Offset(px, hipY);
    const leanP = 0.23;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(px, groundY + 1.5),
        width: 18,
        height: 4.0,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    final shoulder = Offset(
      hip.dx + 12.5 * math.sin(leanP),
      hip.dy - 12.5 * math.cos(leanP),
    );
    final head = Offset(
      shoulder.dx + 5.2 * math.sin(leanP * 0.7),
      shoulder.dy - 5.6 * math.cos(leanP * 0.7),
    );

    final cBack = accentColor.withValues(alpha: dark ? 0.42 : 0.45);
    final cFront = accentColor.withValues(alpha: dark ? 0.80 : 0.90);
    _drawPackLeg(canvas, hip, phase + math.pi, 10.2, cBack);
    _drawPackArm(canvas, shoulder, phase, 8.0, cBack);
    canvas.drawLine(
      hip,
      shoulder,
      Paint()
        ..color = cFront
        ..strokeWidth = 4.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      head,
      4.0,
      Paint()
        ..color = (dark ? Colors.white : const Color(0xFF334155)).withValues(
          alpha: dark ? 0.84 : 0.88,
        ),
    );
    _drawPackLeg(canvas, hip, phase, 10.2, cFront);
    _drawPackArm(canvas, shoulder, phase + math.pi, 8.0, cFront);
  }

  void _drawPackLeg(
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
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      knee,
      ankle,
      Paint()
        ..color = color
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawPackArm(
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
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      elbow,
      hand,
      Paint()
        ..color = color
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawHeroRunner(Canvas canvas, double rx, double groundY) {
    final bounce = -math.cos(2 * heroStride) * 2.5;
    final hipY = groundY - 34.5 + bounce - jumpHeight;
    final hip = Offset(rx, hipY);

    final shortsColor = dark ? const Color(0xFF334155) : AppColors.ink;
    final jerseyColor = dark ? Colors.white : AppColors.primary;
    final headColor = dark ? Colors.white : const Color(0xFFF3C6A5);
    final frontLimbColor = dark ? Colors.white : const Color(0xFFE9B38C);
    final backLimbColor =
        dark ? const Color(0xBDFFE3D6) : const Color(0xFFD1966E);
    final frontShoeColor =
        dark ? const Color(0xFFFFE066) : const Color(0xFFF59E0B);
    final backShoeColor =
        dark ? const Color(0xFFE0B84C) : const Color(0xFFD97706);

    if (boost > 0.08 || lean > 0.29 || isDragging) {
      final auraAlpha = (dark ? 0.16 : 0.12) + boost * 0.20;
      canvas.drawCircle(
        Offset(rx, hipY - 9),
        28 + boost * 16,
        Paint()
          ..color = (dark ? const Color(0xFFFFE066) : AppColors.primary)
              .withValues(alpha: auraAlpha),
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(rx - 4, hipY - 8), radius: 22 + boost * 10),
        math.pi * 0.65,
        math.pi * 0.70,
        false,
        Paint()
          ..color = (dark ? const Color(0xFFFFE066) : AppColors.primary)
              .withValues(alpha: 0.28 + boost * 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Bayangan halus di bawah kaki pelari
    final heightFactor = (1.0 - jumpHeight / 30.0).clamp(0.32, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(rx + 2, groundY + 1.8),
        width: (32 + bounce * 1.4) * heightFactor,
        height: 6.2 * heightFactor,
      ),
      Paint()
        ..color = Colors.black.withValues(
          alpha: (0.28 + bounce * 0.018) * heightFactor,
        ),
    );

    final streakSpecs = [
      (dy: -21.0, dx: -20.0, len: 20.0, alpha: 0.48),
      (dy: -10.0, dx: -25.0, len: 30.0, alpha: 0.62),
      (dy: 0.0, dx: -22.0, len: 24.0, alpha: 0.50),
      (dy: 11.0, dx: -18.0, len: 18.0, alpha: 0.40),
    ];
    for (var i = 0; i < streakSpecs.length; i++) {
      final s = streakSpecs[i];
      final flicker = 0.75 + 0.25 * math.sin(heroStride * 2 + i * 1.4);
      final endX = rx + s.dx;
      final startX = endX - (s.len + boost * 24) * flicker;
      final y = hipY + s.dy;
      canvas.drawLine(
        Offset(startX, y),
        Offset(endX, y),
        Paint()
          ..color = (i == 1 && boost > 0.25
                  ? (dark ? const Color(0xFFFFE066) : const Color(0xFFF59E0B))
                  : (dark ? Colors.white : AppColors.primary))
              .withValues(
                alpha: (s.alpha * (dark ? 1.0 : 0.65) + boost * 0.24) * flicker,
              )
          ..strokeWidth = 2.0 + boost * 0.7
          ..strokeCap = StrokeCap.round,
      );
    }

    const torsoLen = 20.5;
    final shoulder = Offset(
      hip.dx + torsoLen * math.sin(lean),
      hip.dy - torsoLen * math.cos(lean),
    );
    final headCenter = Offset(
      shoulder.dx + 8.0 * math.sin(lean * 0.7),
      shoulder.dy - 8.5 * math.cos(lean * 0.7),
    );

    _drawHeroLeg(
      canvas,
      hip,
      heroStride + math.pi,
      backLimbColor,
      backShoeColor,
      shortsColor,
    );
    _drawHeroArm(canvas, shoulder, heroStride, backLimbColor, shortsColor);

    final ribbonWave = math.sin(2 * heroStride) * (3.0 + boost * 2.0);
    final ribbonPath = Path()
      ..moveTo(headCenter.dx - 5.0, headCenter.dy - 1.5)
      ..quadraticBezierTo(
        headCenter.dx - 14.0,
        headCenter.dy - 3.6 + ribbonWave,
        headCenter.dx - 21.0 - boost * 7.0,
        headCenter.dy + 1.0 - ribbonWave * 0.7,
      );
    canvas.drawPath(
      ribbonPath,
      Paint()
        ..color = dark ? const Color(0xFFFFE066) : AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawLine(
      hip,
      shoulder,
      Paint()
        ..color = jerseyColor
        ..strokeWidth = 8.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(hip, 5.4, Paint()..color = shortsColor);

    final chestCenter = Offset.lerp(hip, shoulder, 0.56)!;
    canvas.save();
    canvas.translate(chestCenter.dx, chestCenter.dy);
    canvas.rotate(lean);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4.2, -4.2, 10.2, 8.4),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFFE066),
    );
    _bibPainter.paint(canvas, const Offset(-3.0, -3.2));
    canvas.restore();

    canvas.drawCircle(headCenter, 6.2, Paint()..color = headColor);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.rotate(lean * 0.45);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 6.4),
      math.pi * 0.95,
      math.pi * 1.15,
      true,
      Paint()..color = shortsColor,
    );
    canvas.drawLine(
      const Offset(4.0, -2.2),
      const Offset(10.5, -1.2),
      Paint()
        ..color = shortsColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    _drawHeroLeg(
      canvas,
      hip,
      heroStride,
      frontLimbColor,
      frontShoeColor,
      shortsColor,
    );
    _drawHeroArm(
      canvas,
      shoulder,
      heroStride + math.pi,
      frontLimbColor,
      frontShoeColor,
    );
  }

  void _drawHeroLeg(
    Canvas canvas,
    Offset hip,
    double p,
    Color limbColor,
    Color shoeColor,
    Color shortsColor,
  ) {
    const thighLen = 16.0;
    const shinLen = 16.0;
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
      ankle.dx + 7.8 * math.sin(footAngle),
      ankle.dy + 7.8 * math.cos(footAngle),
    );

    final shortEnd = Offset.lerp(hip, knee, 0.38)!;
    canvas.drawLine(
      hip,
      knee,
      Paint()
        ..color = limbColor
        ..strokeWidth = 5.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      hip,
      shortEnd,
      Paint()
        ..color = shortsColor
        ..strokeWidth = 6.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      knee,
      ankle,
      Paint()
        ..color = limbColor
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      ankle,
      toe,
      Paint()
        ..color = shoeColor
        ..strokeWidth = 5.0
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
    const upperLen = 12.2;
    const forearmLen = 11.2;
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
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      elbow,
      hand,
      Paint()
        ..color = limbColor
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round,
    );
    final wrist = Offset.lerp(elbow, hand, 0.78)!;
    canvas.drawCircle(wrist, 2.3, Paint()..color = bandColor);
  }

  @override
  bool shouldRepaint(covariant _EventsRaceStage3DPainter oldDelegate) => true;
}
