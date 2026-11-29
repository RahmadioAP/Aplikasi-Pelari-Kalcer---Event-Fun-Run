import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_config.dart';
import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import 'photographer_cubit.dart';

enum _PhotoFilter { all, sold, unsold, hidden }

enum _PhotoSort { newest, bestSelling }

class DashboardTab extends StatefulWidget {
  final SessionUser user;
  const DashboardTab({super.key, required this.user});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _showGross = false;
  bool _hideAmount = false;
  _PhotoFilter _filter = _PhotoFilter.all;
  _PhotoSort _sort = _PhotoSort.newest;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  List<EventPhoto> _filteredPhotos(List<EventPhoto> source) {
    final list = source.where((p) {
      switch (_filter) {
        case _PhotoFilter.all:
          return true;
        case _PhotoFilter.sold:
          return p.soldCount > 0;
        case _PhotoFilter.unsold:
          return p.soldCount == 0 && !p.hidden;
        case _PhotoFilter.hidden:
          return p.hidden;
      }
    }).toList();

    switch (_sort) {
      case _PhotoSort.newest:
        list.sort((a, b) => b.takenAt.compareTo(a.takenAt));
      case _PhotoSort.bestSelling:
        list.sort((a, b) => b.soldCount.compareTo(a.soldCount));
    }
    return list;
  }

  void _openPhotoDetail(BuildContext context, EventPhoto photo) {
    HapticFeedback.selectionClick();
    final surface = AppColors.surfaceOf(context);
    final inner = AppColors.innerSurfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(photo.imageUrl),
                      if (photo.hidden)
                        Container(
                          color: Colors.black54,
                          alignment: Alignment.center,
                          child: Text(
                            context.tr('Disembunyikan'),
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            context.tr('{count} terjual', {
                              'count': photo.soldCount,
                            }),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                photo.eventName,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.place_outlined, size: 15, color: muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${photo.spot} • ${context.shortDate(photo.takenAt)}',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: inner,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: line),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Harga satuan'),
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.money(photo.price),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 30, color: line),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Total penjualan'),
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.money(
                              photo.price * photo.soldCount,
                              freeWhenZero: false,
                            ),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (photo.bibs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  context.tr('Nomor BIB Terdeteksi'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final bib in photo.bibs)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '#$bib',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PhotographerCubit>();
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);

    return SafeArea(
      child: BlocBuilder<PhotographerCubit, Load<PhotographerDashboard>>(
        builder: (context, s) => loadView<PhotographerDashboard>(
          s,
          onRetry: cubit.load,
          builder: (d) {
            final filtered = _filteredPhotos(d.photos);
            final displayRevenue = _showGross
                ? d.stats.grossRevenue
                : d.stats.netRevenue;
            final formattedRevenue = context.money(
              displayRevenue,
              freeWhenZero: false,
            );

            return RefreshIndicator(
              onRefresh: cubit.load,
              color: AppColors.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  // ── Header ────────────────────────────────────────────────
                  FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _anim,
                      curve: const Interval(0, 0.55, curve: Curves.easeOut),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const PelariKalcerLogo(size: 28),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.camera_alt_rounded,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    context.tr('Fotografer'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('Halo, {name}! 📸', {
                            'name': widget.user.name.split(' ').first,
                          }),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: ink,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr('Pantau penjualan & kelola galeri fotomu'),
                          style: TextStyle(color: muted, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Interactive Earnings Hero Card ────────────────────────
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFF7A45), AppColors.primary],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Toggle Net / Gross pill
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _showGross = !_showGross);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.20),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.swap_horiz_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      context.tr(
                                        _showGross
                                            ? 'Pendapatan Kotor'
                                            : 'Pendapatan Bersih',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            // Hide/Show amount toggle
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _hideAmount = !_hideAmount);
                              },
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _hideAmount
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(
                            _hideAmount
                                ? context.tr('Rp •••••••')
                                : formattedRevenue,
                            key: ValueKey('$_showGross-$_hideAmount'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _showGross
                              ? context.tr(
                                  'Total sebelum potongan platform {percent}%',
                                  {'percent': AppConfig.platformFeePercent},
                                )
                              : context.tr(
                                  'Ketuk label di atas untuk lihat pendapatan kotor',
                                ),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── 3-Column Interactive Stats Row ────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStatCard(
                          icon: Icons.photo_library_rounded,
                          label: 'Diunggah',
                          value: '${d.stats.totalPhotos}',
                          surface: surface,
                          line: line,
                          ink: ink,
                          muted: muted,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _filter = _PhotoFilter.all);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatCard(
                          icon: Icons.shopping_bag_rounded,
                          label: 'Terjual',
                          value: '${d.stats.totalSold}',
                          surface: surface,
                          line: line,
                          ink: ink,
                          muted: muted,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _filter = _PhotoFilter.sold);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniStatCard(
                          icon: Icons.percent_rounded,
                          label: 'Potongan',
                          value: '${AppConfig.platformFeePercent}%',
                          surface: surface,
                          line: line,
                          ink: ink,
                          muted: muted,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // ── Gallery Header + Sort Toggle ──────────────────────────
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                context.tr('Foto Pelari Kalcer Fun Run'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${filtered.length}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (d.photos.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _sort = _sort == _PhotoSort.newest
                                  ? _PhotoSort.bestSelling
                                  : _PhotoSort.newest;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sort_rounded,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  context.tr(
                                    _sort == _PhotoSort.newest
                                        ? 'Terbaru'
                                        : 'Terlaris',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),

                  if (d.photos.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _FilterChipPill(
                            label: 'Semua',
                            selected: _filter == _PhotoFilter.all,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _filter = _PhotoFilter.all);
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipPill(
                            label: 'Terjual',
                            selected: _filter == _PhotoFilter.sold,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _filter = _PhotoFilter.sold);
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipPill(
                            label: 'Belum terjual',
                            selected: _filter == _PhotoFilter.unsold,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _filter = _PhotoFilter.unsold);
                            },
                          ),
                          const SizedBox(width: 8),
                          _FilterChipPill(
                            label: 'Disembunyikan',
                            selected: _filter == _PhotoFilter.hidden,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _filter = _PhotoFilter.hidden);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // ── Photo Grid / Empty State ──────────────────────────────
                  if (d.photos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: MessageView(
                        icon: Icons.add_a_photo_outlined,
                        text:
                            'Belum ada foto.\nBuka tab Upload untuk menambahkan foto event pertamamu.',
                      ),
                    )
                  else if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: MessageView(
                        icon: Icons.filter_list_off_rounded,
                        text: 'Tidak ada foto pada filter ini.',
                        actionLabel: 'Tampilkan semua',
                        onAction: () =>
                            setState(() => _filter = _PhotoFilter.all),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => _PhotoThumb(
                        photo: filtered[i],
                        onTap: () => _openPhotoDetail(context, filtered[i]),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MiniStatCard extends StatefulWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color surface;
  final Color line;
  final Color ink;
  final Color muted;
  final VoidCallback? onTap;

  const _MiniStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.surface,
    required this.line,
    required this.ink,
    required this.muted,
    this.onTap,
  });

  @override
  State<_MiniStatCard> createState() => _MiniStatCardState();
}

class _MiniStatCardState extends State<_MiniStatCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap!();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: widget.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: widget.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(widget.icon, size: 18, color: AppColors.primary),
              const SizedBox(height: 8),
              Text(
                widget.value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: widget.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                context.tr(widget.label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: widget.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final muted = AppColors.mutedOf(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.primary : line),
        ),
        child: Text(
          context.tr(label),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? Colors.white : muted,
          ),
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatefulWidget {
  final EventPhoto photo;
  final VoidCallback onTap;
  const _PhotoThumb({required this.photo, required this.onTap});

  @override
  State<_PhotoThumb> createState() => _PhotoThumbState();
}

class _PhotoThumbState extends State<_PhotoThumb> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetImage(photo.imageUrl),
              if (photo.hidden)
                Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  child: Text(
                    context.tr('Disembunyikan'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Positioned(
                left: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    context.tr('{count} terjual', {'count': photo.soldCount}),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
