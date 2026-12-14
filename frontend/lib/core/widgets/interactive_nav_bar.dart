import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';

class InteractiveNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;

  const InteractiveNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

/// Polished, silky-smooth Pop-Out Elevated Tab bottom navigation bar:
/// a single shared elevated squircle badge glides smoothly between tabs
/// (via tap or horizontal drag) with a gentle arc lift, click-burst halo,
/// and seamless icon/label crossfades.
class InteractiveNavBar extends StatefulWidget {
  final int currentIndex;
  final List<InteractiveNavItem> items;
  final ValueChanged<int> onTap;

  const InteractiveNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  @override
  State<InteractiveNavBar> createState() => _InteractiveNavBarState();
}

class _InteractiveNavBarState extends State<InteractiveNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _glideCtrl;
  late final AnimationController _burstCtrl;
  late Animation<double> _posAnim;
  double? _dragPos;
  int? _lastHovered;

  @override
  void initState() {
    super.initState();
    _glideCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _posAnim = AlwaysStoppedAnimation(widget.currentIndex.toDouble());
  }

  @override
  void didUpdateWidget(covariant InteractiveNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex && _dragPos == null) {
      _posAnim =
          Tween<double>(
            begin: _posAnim.value,
            end: widget.currentIndex.toDouble(),
          ).animate(
            CurvedAnimation(parent: _glideCtrl, curve: Curves.easeOutCubic),
          );
      _glideCtrl
        ..reset()
        ..forward();
      _burstCtrl
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _glideCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _updateDrag(double localX, double itemWidth) {
    final pos = (localX / itemWidth - 0.5).clamp(
      0.0,
      widget.items.length - 1.0,
    );
    final hovered = pos.round();
    if (_lastHovered != hovered) {
      HapticFeedback.selectionClick();
      _lastHovered = hovered;
      _burstCtrl
        ..reset()
        ..forward();
    }
    setState(() => _dragPos = pos);
  }

  void _endDrag() {
    if (_dragPos == null) return;
    final target = _dragPos!.round().clamp(0, widget.items.length - 1);
    final start = _dragPos!;
    _dragPos = null;
    _lastHovered = null;
    _posAnim = Tween<double>(
      begin: start,
      end: target.toDouble(),
    ).animate(CurvedAnimation(parent: _glideCtrl, curve: Curves.easeOutCubic));
    _glideCtrl
      ..reset()
      ..forward();
    if (target != widget.currentIndex) {
      widget.onTap(target);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    const barHeight = 66.0;
    const badgeSize = 48.0;

    return Container(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final itemWidth = width / widget.items.length;

              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (d) =>
                    _updateDrag(d.localPosition.dx, itemWidth),
                onHorizontalDragUpdate: (d) =>
                    _updateDrag(d.localPosition.dx, itemWidth),
                onHorizontalDragEnd: (_) => _endDrag(),
                onHorizontalDragCancel: _endDrag,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_glideCtrl, _burstCtrl]),
                  builder: (context, _) {
                    final pos = _dragPos ?? _posAnim.value;
                    final centerX = (pos + 0.5) * itemWidth;
                    final activeIdx = _dragPos != null
                        ? _dragPos!.round().clamp(0, widget.items.length - 1)
                        : widget.currentIndex;

                    // Gentle extra lift while gliding between tabs
                    final glideFrac = _glideCtrl.isAnimating
                        ? math.sin(_glideCtrl.value * math.pi)
                        : 0.0;
                    final badgeTop = -17.0 - glideFrac * 4.0;
                    final burstT = _burstCtrl.isAnimating
                        ? _burstCtrl.value
                        : 0.0;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Base floating bar
                        Container(
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppColors.lineOf(context),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                        ),

                        // Expanding burst halo behind the gliding badge
                        if (burstT > 0.0 && burstT < 1.0)
                          Positioned(
                            left: centerX - (badgeSize + burstT * 24) / 2,
                            top: badgeTop - (burstT * 24) / 2,
                            width: badgeSize + burstT * 24,
                            height: badgeSize + burstT * 24,
                            child: IgnorePointer(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    18 + burstT * 10,
                                  ),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: (1.0 - burstT) * 0.45,
                                    ),
                                    width: 2.2 * (1.0 - burstT * 0.5),
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // Single shared gliding elevated squircle badge
                        Positioned(
                          left: centerX - badgeSize / 2,
                          top: badgeTop,
                          width: badgeSize,
                          height: badgeSize,
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFFF7A45),
                                    AppColors.primary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: AppColors.surfaceOf(context),
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.36,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                        opacity: anim,
                                        child: ScaleTransition(
                                          scale: Tween<double>(
                                            begin: 0.72,
                                            end: 1.0,
                                          ).animate(anim),
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    widget.items[activeIdx].activeIcon,
                                    key: ValueKey(activeIdx),
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Interactive tab slots
                        SizedBox(
                          height: barHeight,
                          child: Row(
                            children: [
                              for (int i = 0; i < widget.items.length; i++)
                                Expanded(
                                  child: _SmoothTabSlot(
                                    item: widget.items[i],
                                    selected: i == activeIdx,
                                    proximity: (1.0 - (pos - i).abs()).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onTap(i);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SmoothTabSlot extends StatefulWidget {
  final InteractiveNavItem item;
  final bool selected;
  final double proximity;
  final VoidCallback onTap;

  const _SmoothTabSlot({
    required this.item,
    required this.selected,
    required this.proximity,
    required this.onTap,
  });

  @override
  State<_SmoothTabSlot> createState() => _SmoothTabSlotState();
}

class _SmoothTabSlotState extends State<_SmoothTabSlot> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    // Smoothly fade out the inline icon as the floating badge arrives
    final iconOpacity = (1.0 - widget.proximity * 1.4).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Opacity(
                opacity: iconOpacity,
                child: Transform.translate(
                  offset: Offset(0, -widget.proximity * 8),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        widget.item.icon,
                        color: AppColors.mutedOf(context),
                        size: 22,
                      ),
                      if (widget.item.badgeCount > 0)
                        Positioned(
                          right: -8,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              widget.item.badgeCount > 9
                                  ? '9+'
                                  : '${widget.item.badgeCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 5),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: selected ? 11.5 : 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected
                      ? AppColors.primary
                      : AppColors.mutedOf(context),
                ),
                child: Text(
                  context.tr(widget.item.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
