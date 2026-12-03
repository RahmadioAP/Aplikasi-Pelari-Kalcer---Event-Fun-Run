import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import 'event_detail_screen.dart';
import 'runner_cubits.dart';

// ─── Distance filter chips ───────────────────────────────────────────────────
const _kDistanceFilters = <(String, int?)>[
  ('Semua', null),
  ('3K', 3),
  ('5K', 5),
  ('10K', 10),
  ('21K', 21),
  ('42K', 42),
];

// ─── Quick city chips ───────────────────────────────────────────────────────
const _kQuickCities = <String>[
  'Jakarta',
  'Surabaya',
  'Bandung',
  'Yogyakarta',
  'Bogor',
  'Cirebon',
  'Semarang',
  'Solo',
  'Malang',
  'Batu',
  'Denpasar',
  'Lombok',
  'Medan',
  'Padang',
  'Batam',
  'Palembang',
  'Pontianak',
  'Balikpapan',
  'Samarinda',
  'Makassar',
  'Manado',
  'Jayapura',
];

class EventsTab extends StatefulWidget {
  final SessionUser user;
  const EventsTab({super.key, required this.user});

  @override
  State<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<EventsTab>
    with TickerProviderStateMixin {
  Timer? _debounce;
  late final AnimationController _headerAnim;
  late final AnimationController _ambientCtrl;
  late final AnimationController _pulseCtrl;
  bool _animationsDisabled = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _searchFocused = false;
  String? _selectedCity;

  @override
  void initState() {
    super.initState();
    _headerAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..forward();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _searchFocus.addListener(() {
      if (mounted) {
        final focused = _searchFocus.hasFocus;
        setState(() => _searchFocused = focused);
        if (focused) _triggerHeaderPulse();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disabled != _animationsDisabled ||
        (!_ambientCtrl.isAnimating && !disabled)) {
      _animationsDisabled = disabled;
      if (disabled) {
        _ambientCtrl.stop();
      } else if (!_ambientCtrl.isAnimating) {
        _ambientCtrl.repeat();
      }
    }
  }

  void _triggerHeaderPulse() {
    if (_animationsDisabled) return;
    _pulseCtrl.forward(from: 0);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _headerAnim.dispose();
    _ambientCtrl.dispose();
    _pulseCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearch(String q) {
    setState(() {
      _selectedCity = _kQuickCities.contains(q.trim()) ? q.trim() : null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) context.read<EventsCubit>().setQuery(q);
    });
  }

  void _selectCity(String city) {
    HapticFeedback.selectionClick();
    _triggerHeaderPulse();
    _debounce?.cancel();
    final next = _selectedCity == city ? null : city;
    setState(() {
      _selectedCity = next;
      _searchCtrl.text = next ?? '';
      _searchCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _searchCtrl.text.length),
      );
    });
    context.read<EventsCubit>().setQuery(next ?? '');
  }

  void _clearSearch() {
    HapticFeedback.lightImpact();
    _debounce?.cancel();
    setState(() {
      _selectedCity = null;
      _searchCtrl.clear();
    });
    context.read<EventsCubit>().setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EventsCubit>();
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);
    final dark = AppColors.isDark(context);
    final activeLift = (_searchFocused || _selectedCity != null) ? 0.14 : 0.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ────────────────────────────────────────────────────────
            FadeTransition(
              opacity: CurvedAnimation(
                parent: _headerAnim,
                curve: const Interval(0, 0.6, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0, -0.04),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: _headerAnim,
                        curve: const Interval(
                          0,
                          0.6,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                    ),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_ambientCtrl, _pulseCtrl]),
                  builder: (context, headerBody) {
                    final t = _ambientCtrl.value;
                    final wave = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
                    final pulse = math
                        .sin(
                          Curves.easeOutCubic.transform(_pulseCtrl.value) *
                              math.pi,
                        )
                        .clamp(0.0, 1.0);

                    final animatedColors = dark
                        ? [
                            Color.lerp(
                              const Color(0xFF8C3B0C),
                              const Color(0xFFE08832),
                              (wave * 0.72 + pulse * 0.28 + activeLift).clamp(
                                0.0,
                                1.0,
                              ),
                            )!,
                            Color.lerp(
                              const Color(0xFFBD641D),
                              const Color(0xFF6B2D08),
                              wave * 0.72,
                            )!,
                          ]
                        : [
                            Color.lerp(
                              const Color(0xFFFF3D0A),
                              const Color(0xFFFFB224),
                              (wave * 0.78 + pulse * 0.22 + activeLift).clamp(
                                0.0,
                                1.0,
                              ),
                            )!,
                            Color.lerp(
                              const Color(0xFFFF6E1A),
                              const Color(0xFFFF4B12),
                              (1 - wave) * 0.75 + pulse * 0.25,
                            )!,
                            Color.lerp(
                              AppColors.primary,
                              const Color(0xFFFF981A),
                              (wave * 0.78 + pulse * 0.22 + activeLift).clamp(
                                0.0,
                                1.0,
                              ),
                            )!,
                          ];

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment(-1.2 + wave * 1.4, -1.0),
                          end: Alignment(1.2 - wave * 0.9, 1.0),
                          colors: animatedColors,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(28),
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(
                            alpha: (_searchFocused ? 0.3 : 0.16) + pulse * 0.16,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(
                              alpha: (dark ? 0.26 : 0.22) + pulse * 0.10,
                            ),
                            blurRadius: (_searchFocused ? 26 : 18) + pulse * 6,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _EventsHeaderShimmerPainter(
                                  phase: t,
                                  pulse: pulse,
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _EventsHeaderTrackPatternPainter(
                                  phase: t,
                                  pulse: pulse,
                                ),
                              ),
                            ),
                          ),
                          headerBody!,
                          Positioned(
                            top: MediaQuery.paddingOf(context).top + 24,
                            right: 16,
                            child: GestureDetector(
                              key: const ValueKey('events-header-runner'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _triggerHeaderPulse();
                              },
                              child: ExcludeSemantics(
                                child: _AnimatedHeaderRunnerIcon(
                                  phase: t,
                                  pulse: pulse,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          MediaQuery.paddingOf(context).top + 16,
                          16,
                          18,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: logo
                            const PelariKalcerLogo(size: 28, light: true),
                            const SizedBox(height: 14),
                            // Interactive Hero Title + Quick City Shortcut
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        children: [
                                          Text(
                                            context.tr('Mau '),
                                            style: TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                              height: 1.15,
                                              letterSpacing: -0.4,
                                            ),
                                          ),
                                          ShaderMask(
                                            shaderCallback: (bounds) =>
                                                const LinearGradient(
                                                  colors: [
                                                    Colors.white,
                                                    Color(0xFFFFF0C2),
                                                  ],
                                                ).createShader(bounds),
                                            child: const Text(
                                              'Fun Run',
                                              style: TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                                height: 1.15,
                                                letterSpacing: -0.4,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        context.tr('kemana pekan ini?'),
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          height: 1.15,
                                          letterSpacing: -0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOutBack,
                                  switchOutCurve: Curves.easeIn,
                                  transitionBuilder: (child, animation) =>
                                      FadeTransition(
                                        opacity: animation,
                                        child: ScaleTransition(
                                          scale: animation,
                                          child: child,
                                        ),
                                      ),
                                  child:
                                      _selectedCity != null ||
                                          _searchCtrl.text.isNotEmpty
                                      ? GestureDetector(
                                          key: const ValueKey('reset-action'),
                                          onTap: _clearSearch,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.refresh_rounded,
                                                  size: 14,
                                                  color: AppColors.primary,
                                                ),
                                                SizedBox(width: 4),
                                                Text(
                                                  context.tr('Reset'),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : const SizedBox(
                                          key: ValueKey('no-reset-action'),
                                          width: 0,
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Interactive Quick City Selector
                            SizedBox(
                              height: 32,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final city in _kQuickCities)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: _CityChip(
                                        city: city,
                                        selected: _selectedCity == city,
                                        onTap: () => _selectCity(city),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Interactive Search Field with Focus Glow & Clear Button
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              decoration: BoxDecoration(
                                color: surface,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: _searchFocused
                                      ? AppColors.primary
                                      : line,
                                  width: _searchFocused ? 1.5 : 1,
                                ),
                                boxShadow: _searchFocused
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.16,
                                          ),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : (AppColors.isDark(context)
                                          ? null
                                          : [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.04,
                                                ),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ]),
                              ),
                              child: TextField(
                                controller: _searchCtrl,
                                focusNode: _searchFocus,
                                onChanged: _onSearch,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  hintText: context.tr(
                                    'Cari event, kota, lokasi...',
                                  ),
                                  hintStyle: TextStyle(
                                    color: muted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  prefixIcon: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 180),
                                    transitionBuilder: (child, animation) =>
                                        ScaleTransition(
                                          scale: animation,
                                          child: child,
                                        ),
                                    child: Icon(
                                      _searchFocused
                                          ? Icons.search_rounded
                                          : Icons.travel_explore_rounded,
                                      key: ValueKey(_searchFocused),
                                      color: _searchFocused
                                          ? AppColors.primary
                                          : muted,
                                      size: 22,
                                    ),
                                  ),
                                  suffixIcon: _searchCtrl.text.isNotEmpty
                                      ? IconButton(
                                          onPressed: _clearSearch,
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: muted,
                                          ),
                                        )
                                      : null,
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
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

            const SizedBox(height: 14),

            // ── Distance Filter Chips ─────────────────────────────────────────
            FadeTransition(
              opacity: CurvedAnimation(
                parent: _headerAnim,
                curve: const Interval(0.2, 0.75, curve: Curves.easeOut),
              ),
              child: SizedBox(
                height: 54,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: line),
                    boxShadow: dark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Center(
                    child: SizedBox(
                      height: 38,
                      child: BlocBuilder<EventsCubit, Load<List<RunEvent>>>(
                        builder: (context, _) {
                          return ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            children: [
                              for (final o in _kDistanceFilters)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _FilterPill(
                                    label: context.tr(o.$1),
                                    selected: cubit.distance == o.$2,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _triggerHeaderPulse();
                                      cubit.setDistance(o.$2);
                                    },
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // ── Event List ────────────────────────────────────────────────────
            Expanded(
              child: BlocBuilder<EventsCubit, Load<List<RunEvent>>>(
                builder: (context, s) => loadView<List<RunEvent>>(
                  s,
                  onRetry: cubit.load,
                  isEmpty: (d) => d.isEmpty,
                  emptyText:
                      'Event tidak ditemukan.\nCoba kata kunci atau jarak lain.',
                  emptyIcon: Icons.search_off_rounded,
                  builder: (events) {
                    // Split upcoming vs past
                    final upcoming = events.where((e) => !e.isPast).toList();
                    final past = events.where((e) => e.isPast).toList();
                    final openRegistrationCount = upcoming.where((event) {
                      final category = event.registrationCategory;
                      return category != null && !category.soldOut;
                    }).length;
                    return RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: cubit.load,
                      child: CustomScrollView(
                        slivers: [
                          if (upcoming.isNotEmpty) ...[
                            _SectionHeader(
                              label: context.tr('Event Mendatang'),
                              count: upcoming.length,
                              statusCount: openRegistrationCount,
                              statusOpen: openRegistrationCount > 0,
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (_, i) => Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _EventEntrance(
                                      key: ValueKey(upcoming[i].id),
                                      child: _EventCard(
                                        event: upcoming[i],
                                        onTap: () => _openDetail(
                                          context,
                                          upcoming[i],
                                          cubit,
                                        ),
                                      ),
                                    ),
                                  ),
                                  childCount: upcoming.length,
                                ),
                              ),
                            ),
                          ],
                          if (past.isNotEmpty) ...[
                            _SectionHeader(
                              label: context.tr('Event Selesai'),
                              count: past.length,
                              muted: true,
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (_, i) => Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _EventEntrance(
                                      key: ValueKey(past[i].id),
                                      child: _EventCard(
                                        event: past[i],
                                        onTap: () => _openDetail(
                                          context,
                                          past[i],
                                          cubit,
                                        ),
                                        dim: true,
                                      ),
                                    ),
                                  ),
                                  childCount: past.length,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, RunEvent event, EventsCubit cubit) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventDetailScreen(
          event: event,
          user: widget.user,
          onRegistered: () {
            context.read<TicketsCubit>().load();
            cubit.load();
          },
        ),
      ),
    );
  }
}

class _AnimatedHeaderRunnerIcon extends StatelessWidget {
  final double phase;
  final double pulse;

  const _AnimatedHeaderRunnerIcon({required this.phase, required this.pulse});

  @override
  Widget build(BuildContext context) {
    final stride = phase * 2 * math.pi;
    final bobY = -math.sin(stride * 3).abs() * 5.2 - pulse * 10.0;
    final surgeX = math.sin(stride * 3) * 4.2 + pulse * 8.0;
    final tilt = -0.07 + math.sin(stride * 3) * 0.06 - pulse * 0.11;
    final glowScale =
        0.88 + 0.22 * (0.5 + 0.5 * math.sin(stride * 2)) + pulse * 0.35;
    final ripplePhase = (phase * 2) % 1.0;

    return SizedBox(
      width: 94,
      height: 70,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 2,
            child: Transform.scale(
              scale: 0.7 + ripplePhase * 0.8 + pulse * 0.35,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: (1 - ripplePhase) * (0.34 + pulse * 0.35),
                    ),
                    width: 1.8,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 6,
            child: Transform.scale(
              scale: glowScale,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14 + pulse * 0.22),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            child: Transform.translate(
              offset: Offset(-pulse * 6, bobY * 0.45),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _RunnerSpeedLine(
                    width: 24 + math.sin(stride * 6) * 7 + pulse * 10,
                    alpha:
                        0.65 +
                        0.32 * (0.5 + 0.5 * math.sin(stride * 6)) +
                        pulse * 0.2,
                  ),
                  const SizedBox(height: 5),
                  _RunnerSpeedLine(
                    width: 17 + math.sin(stride * 6 + 1.3) * 6 + pulse * 12,
                    alpha:
                        0.62 +
                        0.35 * (0.5 + 0.5 * math.sin(stride * 6 + 1.3)) +
                        pulse * 0.25,
                    highlighted:
                        pulse > 0.20 || math.sin(stride * 6 + 1.3) > 0.35,
                  ),
                  const SizedBox(height: 5),
                  _RunnerSpeedLine(
                    width: 21 + math.sin(stride * 6 + 2.6) * 6 + pulse * 9,
                    alpha:
                        0.65 +
                        0.32 * (0.5 + 0.5 * math.sin(stride * 6 + 2.6)) +
                        pulse * 0.2,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 4,
            child: Transform.translate(
              offset: Offset(surgeX, bobY),
              child: Transform.rotate(
                angle: tilt,
                child: Icon(
                  Icons.directions_run_rounded,
                  size: 56,
                  color: Colors.white.withValues(alpha: 0.96),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RunnerSpeedLine extends StatelessWidget {
  final double width;
  final double alpha;
  final bool highlighted;

  const _RunnerSpeedLine({
    required this.width,
    this.alpha = 0.65,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width.clamp(10.0, 40.0),
      height: 2.6,
      decoration: BoxDecoration(
        color: (highlighted ? const Color(0xFFFFF0A6) : Colors.white)
            .withValues(alpha: alpha.clamp(0.20, 1.0)),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _EventsHeaderShimmerPainter extends CustomPainter {
  final double phase;
  final double pulse;

  const _EventsHeaderShimmerPainter({
    required this.phase,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final wave = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);
    final wave2 = 0.5 + 0.5 * math.cos(phase * 2 * math.pi);

    // 1. Bola cahaya hangat bergerak melintasi header
    final orb1Center = Offset(
      size.width * (0.20 + wave * 0.65),
      size.height * (0.22 + wave2 * 0.22),
    );
    final orb1Rect = Rect.fromCircle(center: orb1Center, radius: 115 + pulse * 30);
    canvas.drawCircle(
      orb1Center,
      115 + pulse * 30,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFEA8A).withValues(alpha: 0.26 + pulse * 0.18),
            const Color(0xFFFFEA8A).withValues(alpha: 0.0),
          ],
        ).createShader(orb1Rect),
    );

    final orb2Center = Offset(
      size.width * (0.85 - wave * 0.65),
      size.height * (0.82 - wave2 * 0.28),
    );
    final orb2Rect = Rect.fromCircle(center: orb2Center, radius: 95 + pulse * 24);
    canvas.drawCircle(
      orb2Center,
      95 + pulse * 24,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.18 + pulse * 0.14),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(orb2Rect),
    );

    // 2. Berkas cahaya diagonal menyapu header
    final sweepX = -size.width * 0.45 + phase * size.width * 1.9;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.22 + pulse * 0.18),
          const Color(0xFFFFF5B8).withValues(alpha: 0.26 + pulse * 0.20),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.42, 0.55, 1.0],
      ).createShader(
        Rect.fromLTWH(sweepX, -40, size.width * 0.48, size.height + 80),
      );
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _EventsHeaderShimmerPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.pulse != pulse;
}

class _EventEntrance extends StatelessWidget {
  final Widget child;

  const _EventEntrance({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - progress)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _EventsHeaderTrackPatternPainter extends CustomPainter {
  final double phase;
  final double pulse;

  const _EventsHeaderTrackPatternPainter({
    required this.phase,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final glow = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);
    final bandShift = (phase * 1.0) % 1.0;

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-0.8, -1.2 + bandShift * 2.4),
        end: Alignment(1.0, -0.2 + bandShift * 2.4),
        colors: [
          Colors.white.withValues(alpha: 0.03),
          Colors.white.withValues(alpha: 0.22 + pulse * 0.14),
          Colors.white.withValues(alpha: 0.54 + glow * 0.10 + pulse * 0.20),
          Colors.white.withValues(alpha: 0.18 + pulse * 0.10),
        ],
        stops: const [0.0, 0.35, 0.68, 1.0],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;

    final radius = size.height * 0.16;
    final cometPaint = Paint()
      ..color = const Color(0xFFFFF2B2).withValues(alpha: 0.78 + pulse * 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0 + pulse * 1.0
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90 + pulse * 0.10);

    for (var lane = 0; lane < 7; lane++) {
      var x = -radius * 2 + lane * 7.0 + size.width * 0.18;
      var turnsDown = true;
      final path = Path()..moveTo(x, -radius);

      while (x < size.width + radius * 2) {
        final nextX = x + radius * 2;
        if (turnsDown) {
          path
            ..lineTo(x, size.height - radius)
            ..cubicTo(
              x,
              size.height + radius,
              nextX,
              size.height + radius,
              nextX,
              size.height - radius,
            );
        } else {
          path
            ..lineTo(x, radius)
            ..cubicTo(x, -radius, nextX, -radius, nextX, radius);
        }

        x = nextX;
        turnsDown = !turnsDown;
      }
      canvas.drawPath(path, paint);

      // Komet cahaya berlari mengikuti lekukan lintasan
      if (lane == 1 || lane == 3 || lane == 5) {
        for (final metric in path.computeMetrics()) {
          final total = metric.length;
          if (total <= 0) continue;
          const segLen = 54.0;
          final head = ((phase * 1.0 + lane * 0.19) % 1.0) * total;
          final start = head - segLen;
          if (start < 0) {
            canvas.drawPath(metric.extractPath(0, head), cometPaint);
            canvas.drawPath(
              metric.extractPath(total + start, total),
              cometPaint,
            );
          } else {
            canvas.drawPath(metric.extractPath(start, head), cometPaint);
          }
          final tangent = metric.getTangentForOffset(head);
          if (tangent != null) {
            canvas.drawCircle(tangent.position, 2.8 + pulse * 1.4, dotPaint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EventsHeaderTrackPatternPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.pulse != pulse;
}

// ─── Section Header ───────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;
  final bool muted;
  final int? statusCount;
  final bool statusOpen;

  const _SectionHeader({
    required this.label,
    required this.count,
    this.muted = false,
    this.statusCount,
    this.statusOpen = false,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final mutedColor = AppColors.mutedOf(context);
    final statusColor = statusOpen ? AppColors.success : mutedColor;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(label),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: muted ? mutedColor : ink,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                if (statusCount == null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: muted
                          ? mutedColor.withValues(alpha: 0.12)
                          : AppColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: muted ? mutedColor : AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            if (statusCount != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.24),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        '$statusCount',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 20,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(
                              statusOpen
                                  ? 'Pendaftaran dibuka'
                                  : 'Tidak ada pendaftaran terbuka',
                            ),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(
                              statusOpen
                                  ? 'Event tersedia untuk diikuti'
                                  : 'Cek kembali nanti',
                            ),
                            style: TextStyle(
                              color: mutedColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Filter Pill ──────────────────────────────────────────────────────────────
class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFFFF7A45), AppColors.primary],
                )
              : null,
          color: selected ? null : surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : line,
            width: selected ? 0 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr(label),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : ink,
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: selected
                  ? const Padding(
                      padding: EdgeInsets.only(left: 5),
                      child: Icon(
                        Icons.check_rounded,
                        key: ValueKey('selected-distance'),
                        size: 14,
                        color: Colors.white,
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey('unselected-distance'),
                      width: 0,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Event Card ───────────────────────────────────────────────────────────────
class _EventCard extends StatefulWidget {
  final RunEvent event;
  final VoidCallback onTap;
  final bool dim;

  const _EventCard({
    required this.event,
    required this.onTap,
    this.dim = false,
  });

  @override
  State<_EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<_EventCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Opacity(
          opacity: widget.dim ? 0.72 : 1.0,
          child: Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: line),
              boxShadow: AppColors.isDark(context)
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image with layered overlays
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 7.5,
                      child: NetImage(event.imageUrl),
                    ),
                    // Gradient scrim for bottom text readability
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.55),
                            ],
                            stops: const [0.45, 1.0],
                          ),
                        ),
                      ),
                    ),
                    // Date badge — top left
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 11,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              context.shortDate(event.date),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Past-event photo badge — top right
                    if (event.isPast)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 12,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                context.tr('Foto tersedia'),
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (event.isPast)
                      Positioned(
                        top: 40,
                        left: 10,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: animation,
                                  child: child,
                                ),
                              ),
                          child: Container(
                            key: const ValueKey('registration-closed'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF5E6672),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF5E6672,
                                  ).withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  context.tr('Pendaftaran ditutup'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                // ── Card Body ───────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: ink,
                          height: 1.2,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.place_outlined, size: 15, color: muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${event.venue}, ${event.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  Icons.groups_2_outlined,
                                  size: 15,
                                  color: muted,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  event.organizer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!event.isPast) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.10,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                context.tr('mulai {price}', {
                                  'price': context.money(event.startingPrice),
                                }),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // ── Tap-to-register CTA for upcoming events ─────────────────
                if (!event.isPast)
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: line)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.directions_run_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.tr('Lihat detail & daftar sekarang'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CityChip extends StatefulWidget {
  final String city;
  final bool selected;
  final VoidCallback onTap;

  const _CityChip({
    required this.city,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_CityChip> createState() => _CityChipState();
}

class _CityChipState extends State<_CityChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: widget.selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(
                alpha: widget.selected ? 0.95 : 0.34,
              ),
              width: widget.selected ? 1.3 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  widget.selected
                      ? Icons.check_rounded
                      : Icons.location_on_rounded,
                  key: ValueKey(widget.selected),
                  size: 13,
                  color: widget.selected
                      ? AppColors.primary
                      : Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                widget.city,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: widget.selected
                      ? FontWeight.w700
                      : FontWeight.w600,
                  color: widget.selected ? AppColors.primary : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
