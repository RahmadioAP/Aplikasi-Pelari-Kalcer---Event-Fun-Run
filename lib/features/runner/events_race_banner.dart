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

/// Panggung animasi lari 3D interaktif yang menyatu dan menggantung di tepi
/// bawah header halaman Events (`EventsTab`).
///
/// Menggabungkan:
/// - **Kedalaman 3D perspektif**: efek miring 3D (`Matrix4` perspective) saat
///   disentuh/digeser, jalur lintasan perspektif bertepi timbul, gedung 3D
///   berbayang sisi, serta bayangan melayang berlapis di bawah panggung.
/// - **Transisi menyatu dengan header**: bagian atas panggung semi-transparan
///   sehingga gradien dan kilau header terus mengalir di belakang pelari.
/// - **Interaktif langsung**: ketuk untuk lompat & *sprint boost* dengan kilatan
///   kamera fotografer; geser horizontal untuk mengarahkan pelari dan memiringkan
///   panggung secara 3D.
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
  double _lastWidth = 360;

  final List<_StageParticle> _particles = [];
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
      _boost = math.max(_boost, 0.78);
      _flash = math.max(_flash, 0.85);
      _tiltX = 0.045;
      _flashOrigin = Offset(_runnerX(_lastWidth) + 26, 54);
      _spawnBurst(x: _runnerX(_lastWidth), y: 92, count: 9);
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

    _heroStride =
        (_heroStride + dt * _currentSpeed * 2 * math.pi * 1.30) %
        (2 * math.pi * 1000);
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
      _spawnBurst(x: _runnerX(_lastWidth), y: 92, count: 9);
    }

    if (_boost > 0) _boost = math.max(0.0, _boost - dt * 0.85);
    if (_flash > 0) _flash = math.max(0.0, _flash - dt * 2.4);

    if (_isJumping) {
      _jumpPhase += dt * 1.9;
      if (_jumpPhase >= 1.0) {
        _jumpPhase = 0;
        _isJumping = false;
        _spawnBurst(x: _runnerX(_lastWidth), y: 98, count: 8);
      }
    }

    if (_ripplePos != null) {
      _rippleProgress += dt * 1.85;
      if (_rippleProgress >= 1.0) {
        _ripplePos = null;
        _rippleProgress = 0;
      }
    }

    if (!_isDragging) {
      _dragOffsetX += (0.0 - _dragOffsetX) * math.min(1.0, dt * 6.5);
      _dragVelocityX *= math.pow(0.04, dt).toDouble();
    }

    // Kemiringan 3D halus mengikuti tarikan/lompatan
    final targetTiltY = (-_dragOffsetX / math.max(80.0, _lastWidth)) * 0.14;
    final targetTiltX = (_isJumping ? -0.05 : 0.0) + _boost * 0.045;
    _tiltY += (targetTiltY - _tiltY) * math.min(1.0, dt * 8.0);
    _tiltX += (targetTiltX - _tiltX) * math.min(1.0, dt * 8.0);

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        _particles.removeAt(i);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 145 * dt;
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

  void _spawnBurst({
    required double x,
    required double y,
    required int count,
  }) {
    for (var i = 0; i < count; i++) {
      final vx = -35 - _rng.nextDouble() * 110;
      final vy = -35 - _rng.nextDouble() * 75;
      _particles.add(
        _StageParticle(
          x: x + (_rng.nextDouble() - 0.5) * 14,
          y: y + (_rng.nextDouble() - 0.5) * 6,
          vx: vx,
          vy: vy,
          maxLife: 0.48 + _rng.nextDouble() * 0.34,
          radius: 1.7 + _rng.nextDouble() * 2.1,
          color: switch (i % 3) {
            0 => Colors.white,
            1 => const Color(0xFFFFE066),
            _ => const Color(0xFF99F6E4),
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
    _spawnBurst(x: _runnerX(_lastWidth), y: 94, count: 12);
    _repaintTick.value++;
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animationsDisabled) return;
    _isDragging = true;
    HapticFeedback.selectionClick();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_animationsDisabled) return;
    final limit = math.max(54.0, _lastWidth * 0.28);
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
                  height: 116,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Bayangan 3D hanya di bagian bawah dek lintasan yang menggantung
                      Positioned(
                        left: 4,
                        right: 4,
                        top: 58,
                        bottom: 0,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: widget.dark ? 0.45 : 0.18,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                                BoxShadow(
                                  color: (widget.dark
                                          ? Colors.black
                                          : AppColors.primary)
                                      .withValues(
                                        alpha: widget.dark ? 0.58 : 0.34,
                                      ),
                                  blurRadius: 24,
                                  spreadRadius: -3,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _EventsRaceStage3DPainter(
                            dark: widget.dark,
                            trackScroll: _trackScroll,
                            horizonPhase: _horizonPhase,
                            heroStride: _heroStride,
                            buddyAStride: _buddyAStride,
                            buddyBStride: _buddyBStride,
                            lean: _currentLean,
                            boost: _boost,
                            flash: _flash,
                            flashOrigin: _flashOrigin,
                            jumpHeight: _isJumping
                                ? math.sin(_jumpPhase * math.pi) * 23.0
                                : 0.0,
                            runnerX: _runnerX(constraints.maxWidth),
                            buddyAX:
                                _runnerX(constraints.maxWidth) + _buddyARelX,
                            buddyBX:
                                _runnerX(constraints.maxWidth) + _buddyBRelX,
                            ripplePos: _ripplePos,
                            rippleProgress: _rippleProgress,
                            particles: _particles,
                            lastGateX: _lastGateX,
                            onCameraGateCrossed: (gx, gy) {
                              if (!_animationsDisabled) {
                                _flash = math.max(_flash, 0.85);
                                _flashOrigin = Offset(gx + 10, gy - 14);
                                _spawnBurst(x: gx, y: gy, count: 6);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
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
  final double horizonPhase;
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
  final List<_StageParticle> particles;
  final Map<int, double> lastGateX;
  final void Function(double x, double y) onCameraGateCrossed;

  static const _distances = [3, 5, 10, 21, 42];
  static final List<TextPainter> _distPainters = _distances
      .map(
        (d) => TextPainter(
          text: TextSpan(
            text: '${d}K',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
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
    required this.horizonPhase,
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
    required this.particles,
    required this.lastGateX,
    required this.onCameraGateCrossed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const trackTopY = 58.0;
    const lane2GroundY = 74.0;
    const laneDividerY = 81.0;
    const groundY = 99.0;
    const trackBottomY = 107.0;

    // 1. Siluet 3D kota & taman menyatu di atas latar header (tanpa garis batas atas)
    _draw3DEventHorizon(canvas, w, trackTopY);

    // 2. Dek lintasan 3D menggantung (berbentuk kartu lengkung hanya di bagian dek)
    final deckRect = Rect.fromLTRB(0, trackTopY, w, size.height);
    final deckRRect = RRect.fromRectAndCorners(
      deckRect,
      topLeft: const Radius.circular(14),
      topRight: const Radius.circular(14),
      bottomLeft: const Radius.circular(22),
      bottomRight: const Radius.circular(22),
    );
    canvas.save();
    canvas.clipRRect(deckRRect);

    // Dasar dek lintasan 3D
    canvas.drawRect(
      deckRect,
      Paint()
        ..shader = LinearGradient(
          colors: dark
              ? const [Color(0xE87A3B0E), Color(0xF54A2206)]
              : const [Color(0xECF25E18), Color(0xF7B83206)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(deckRect),
    );

    final trackRect = Rect.fromLTRB(0, trackTopY, w, trackBottomY);
    canvas.drawRect(
      trackRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0x20000000),
            const Color(0x38000000),
            const Color(0x4E000000),
          ],
          stops: const [0.0, 0.5, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(trackRect),
    );

    // Garis kisi perspektif 3D miring menuju titik lenyap di cakrawala
    final centerX = w * 0.5;
    const gridPeriod = 46.0;
    final gridShift = trackScroll % gridPeriod;
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.1;
    for (var x = -gridShift - 60; x < w + gridPeriod + 60; x += gridPeriod) {
      final topX = centerX + (x - centerX) * 0.72;
      canvas.drawLine(Offset(topX, trackTopY), Offset(x, trackBottomY), gridPaint);
    }

    // Bibir lintasan 3D timbul di bagian bawah dek
    canvas.drawLine(
      Offset(0, trackTopY + 0.5),
      Offset(w, trackTopY + 0.5),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.30)
        ..strokeWidth = 1.2,
    );
    canvas.drawLine(
      Offset(0, trackBottomY),
      Offset(w, trackBottomY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.74)
        ..strokeWidth = 2.0,
    );
    canvas.drawRect(
      Rect.fromLTRB(0, trackBottomY + 1, w, size.height),
      Paint()..color = Colors.black.withValues(alpha: 0.34),
    );

    // Garis putus-putus pembagi jalur & chevron boost
    const dashPeriod = 34.0;
    final dashShift = trackScroll % dashPeriod;
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.50 + boost * 0.25)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (var x = -dashShift; x < w + dashPeriod; x += dashPeriod) {
      canvas.drawLine(
        Offset(x, laneDividerY),
        Offset(x + 17, laneDividerY),
        dashPaint,
      );
    }

    const boostPeriod = 210.0;
    final boostShift = trackScroll % boostPeriod;
    for (var bx = -boostShift; bx < w + boostPeriod; bx += boostPeriod) {
      _drawBoostChevron(canvas, bx, (laneDividerY + trackBottomY) / 2);
    }
    canvas.restore();

    // 5. Gerbang jarak 3D (dengan tiang berbayang) + spot kamera fotografer
    final loopSpan = math.max(w + 170.0, 560.0);
    final slotGap = loopSpan / _distances.length;
    for (var i = 0; i < _distances.length; i++) {
      final rawX = (i * slotGap - trackScroll) % loopSpan;
      final x = rawX - 40;
      final prevX = lastGateX[i];
      lastGateX[i] = x;
      if (i.isEven &&
          prevX != null &&
          prevX > runnerX &&
          x <= runnerX &&
          prevX - x < 90) {
        onCameraGateCrossed(x, trackTopY);
      }
      if (x < -40 || x > w + 30) continue;

      final nearRunner = (x - runnerX).abs() < 30;
      // Bayangan tiang di atas lintasan untuk kesan 3D
      canvas.drawLine(
        Offset(x, trackTopY),
        Offset(x - 5, trackTopY + 7),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.22)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(x, trackTopY - 16),
        Offset(x, trackTopY),
        Paint()
          ..color = nearRunner
              ? const Color(0xFFFFE066)
              : Colors.white.withValues(alpha: 0.62)
          ..strokeWidth = nearRunner ? 2.4 : 1.6,
      );
      // Kartu jarak 3D (bayangan + permukaan)
      final badgeRect = Rect.fromLTWH(x + 3, trackTopY - 20, 24, 14);
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect.shift(const Offset(1.5, 2)), const Radius.circular(5)),
        Paint()..color = Colors.black.withValues(alpha: 0.25),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(5)),
        Paint()
          ..color = nearRunner
              ? const Color(0xFFFFD54F).withValues(alpha: 0.45)
              : Colors.black.withValues(alpha: 0.30),
      );
      _distPainters[i].paint(canvas, Offset(x + 6, trackTopY - 18.5));

      if (i.isEven) {
        _drawTracksideCamera(canvas, x - 9, trackTopY, nearRunner);
      }
    }

    // 6. Kilatan kamera fotografer
    if (flash > 0.05) {
      _drawCameraFlash(canvas, flashOrigin, flash);
    }

    // 7. Riak sentuhan
    if (ripplePos != null) {
      final r = 10.0 + rippleProgress * 46.0;
      canvas.drawCircle(
        ripplePos!,
        r,
        Paint()
          ..color = const Color(
            0xFFFFE066,
          ).withValues(alpha: (1 - rippleProgress) * 0.58)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // 8. Pelari rombongan di jalur belakang (skala lebih kecil untuk kedalaman 3D)
    if (buddyBX > -30 && buddyBX < w + 30) {
      _drawPackRunner(
        canvas,
        buddyBX,
        lane2GroundY,
        buddyBStride,
        const Color(0xFF99F6E4),
      );
    }
    if (buddyAX > -30 && buddyAX < w + 30) {
      _drawPackRunner(
        canvas,
        buddyAX,
        lane2GroundY,
        buddyAStride,
        const Color(0xFFFFE082),
      );
    }

    // 9. Pelari utama 3D di jalur depan
    _drawHeroRunner(canvas, runnerX, groundY);

    // 10. Partikel percikan
    for (final p in particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(p.x, p.y),
        p.radius * (0.5 + 0.5 * alpha),
        Paint()..color = p.color.withValues(alpha: alpha * 0.92),
      );
    }
  }

  void _draw3DEventHorizon(Canvas canvas, double w, double trackTopY) {
    // Bukit cakrawala lembut menyatu langsung ke latar header
    final hillPath = Path()..moveTo(0, trackTopY);
    for (var i = 0; i <= 26; i++) {
      final t = i / 26;
      final x = t * w;
      final y =
          trackTopY -
          12 -
          math.sin(t * 2.5 * 2 * math.pi + horizonPhase * 0.5) * 7.0;
      hillPath.lineTo(x, y);
    }
    hillPath
      ..lineTo(w, trackTopY)
      ..close();
    canvas.drawPath(
      hillPath,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );

    // Gedung & pohon taman dengan sisi berbayang 3D (muka depan terang, sisi samping redup)
    const period = 132.0;
    final shift = (trackScroll * 0.22) % period;
    final frontPaint = Paint()..color = Colors.white.withValues(alpha: 0.14);
    final sidePaint = Paint()..color = Colors.black.withValues(alpha: 0.09);
    for (var x = -shift; x < w + period; x += period) {
      // Gedung 1 + sisi 3D kanan
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 10, trackTopY - 24, 15, 24),
          topLeft: const Radius.circular(3),
        ),
        frontPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 25, trackTopY - 22, 4, 22),
          topRight: const Radius.circular(2),
        ),
        sidePaint,
      );

      // Gedung 2 + sisi 3D kanan
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 36, trackTopY - 34, 18, 34),
          topLeft: const Radius.circular(3),
        ),
        frontPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x + 54, trackTopY - 31, 5, 31),
          topRight: const Radius.circular(2),
        ),
        sidePaint,
      );

      // Pohon taman dengan highlight & bayangan bawah
      canvas.drawCircle(Offset(x + 82, trackTopY - 13), 8.5, frontPaint);
      canvas.drawCircle(Offset(x + 84, trackTopY - 11), 6.5, sidePaint);
      canvas.drawCircle(Offset(x + 96, trackTopY - 10), 6.5, frontPaint);
    }
  }

  void _drawTracksideCamera(
    Canvas canvas,
    double cx,
    double groundY,
    bool highlight,
  ) {
    final c = Colors.white.withValues(alpha: highlight ? 0.88 : 0.48);
    canvas.drawLine(
      Offset(cx, groundY - 8),
      Offset(cx - 3, groundY),
      Paint()
        ..color = c
        ..strokeWidth = 1.2,
    );
    canvas.drawLine(
      Offset(cx, groundY - 8),
      Offset(cx + 3, groundY),
      Paint()
        ..color = c
        ..strokeWidth = 1.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, groundY - 10), width: 9, height: 6),
        const Radius.circular(1.5),
      ),
      Paint()..color = c,
    );
  }

  void _drawCameraFlash(Canvas canvas, Offset center, double intensity) {
    final r = 10.0 + (1 - intensity) * 18.0;
    canvas.drawCircle(
      center,
      r,
      Paint()..color = Colors.white.withValues(alpha: intensity * 0.28),
    );
    final starPaint = Paint()
      ..color = const Color(0xFFFFF59D).withValues(alpha: intensity * 0.88)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final ray = 7.0 + intensity * 8.0;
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
  }

  void _drawBoostChevron(Canvas canvas, double x, double cy) {
    final p = Paint()
      ..color = const Color(0xFFFFE066).withValues(alpha: 0.38 + boost * 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < 3; i++) {
      final ox = x + i * 6.5;
      final path = Path()
        ..moveTo(ox, cy - 4)
        ..lineTo(ox + 4, cy)
        ..lineTo(ox, cy + 4);
      canvas.drawPath(path, p);
    }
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
      Paint()..color = Colors.black.withValues(alpha: 0.20),
    );

    final shoulder = Offset(
      hip.dx + 12.5 * math.sin(leanP),
      hip.dy - 12.5 * math.cos(leanP),
    );
    final head = Offset(
      shoulder.dx + 5.2 * math.sin(leanP * 0.7),
      shoulder.dy - 5.6 * math.cos(leanP * 0.7),
    );

    final cBack = accentColor.withValues(alpha: 0.42);
    final cFront = accentColor.withValues(alpha: 0.80);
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
      Paint()..color = Colors.white.withValues(alpha: 0.84),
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

    if (boost > 0.1 || lean > 0.30) {
      canvas.drawCircle(
        Offset(rx, hipY - 9),
        26 + boost * 13,
        Paint()
          ..color = const Color(
            0xFFFFE066,
          ).withValues(alpha: 0.14 + boost * 0.18),
      );
    }

    // Bayangan 3D perspektif lebih lembut & memanjang di atas lintasan
    final heightFactor = (1.0 - jumpHeight / 30.0).clamp(0.32, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(rx + 2, groundY + 1.8),
        width: (32 + bounce * 1.4) * heightFactor,
        height: 6.2 * heightFactor,
      ),
      Paint()
        ..color = Colors.black.withValues(
          alpha: (0.30 + bounce * 0.02) * heightFactor,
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
                  ? const Color(0xFFFFE066)
                  : Colors.white)
              .withValues(alpha: (s.alpha + boost * 0.26) * flicker)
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

    const backLimbColor = Color(0xBDFFE3D6);
    const backShoeColor = Color(0xFFE0B84C);
    _drawHeroLeg(
      canvas,
      hip,
      heroStride + math.pi,
      backLimbColor,
      backShoeColor,
    );
    _drawHeroArm(canvas, shoulder, heroStride, backLimbColor, AppColors.ink);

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
        ..color = const Color(0xFFFFE066)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawLine(
      hip,
      shoulder,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 8.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(hip, 5.4, Paint()..color = AppColors.ink);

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

    canvas.drawCircle(headCenter, 6.2, Paint()..color = Colors.white);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.rotate(lean * 0.45);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 6.4),
      math.pi * 0.95,
      math.pi * 1.15,
      true,
      Paint()..color = AppColors.ink,
    );
    canvas.drawLine(
      const Offset(4.0, -2.2),
      const Offset(10.5, -1.2),
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    _drawHeroLeg(
      canvas,
      hip,
      heroStride,
      Colors.white,
      const Color(0xFFFFE066),
    );
    _drawHeroArm(
      canvas,
      shoulder,
      heroStride + math.pi,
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
        ..color = AppColors.ink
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
