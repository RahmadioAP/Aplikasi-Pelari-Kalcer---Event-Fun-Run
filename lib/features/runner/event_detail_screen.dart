import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import 'register_screen.dart';

class EventDetailScreen extends StatelessWidget {
  final RunEvent event;
  final SessionUser user;
  final VoidCallback onRegistered;

  const EventDetailScreen({
    super.key,
    required this.event,
    required this.user,
    required this.onRegistered,
  });

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);
    final isDark = AppColors.isDark(context);
    final registrationCategory = event.registrationCategory;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ── Collapsing hero image ────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            backgroundColor: isDark ? AppColors.darkBg : Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: _CircleBack(isDark: isDark),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NetImage(event.imageUrl),
                    // gradient scrim for readability
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.65),
                          ],
                          stops: const [0.4, 1.0],
                        ),
                      ),
                    ),
                    // Status badge
                    Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: event.isPast
                              ? Colors.black.withValues(alpha: 0.65)
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: event.isPast
                              ? null
                              : [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.4,
                                    ),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                        ),
                        child: Text(
                          context.tr(
                            event.isPast
                                ? 'Foto tersedia'
                                : 'Pendaftaran dibuka',
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Content ──────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 44, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Event Name
                    Text(
                      event.name,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: ink,
                        letterSpacing: -0.4,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Info pills row
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _InfoPill(
                          icon: Icons.calendar_today_rounded,
                          label: context.fullDate(event.date),
                        ),
                        _InfoPill(
                          icon: Icons.schedule_rounded,
                          label: context.tr('Start {time} WIB', {
                            'time': jam(event.date),
                          }),
                        ),
                        _InfoPill(icon: Icons.place_rounded, label: event.city),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Location card
                    _DetailCard(
                      children: [
                        _DetailRow(
                          icon: Icons.place_outlined,
                          title: context.tr('Lokasi'),
                          body: '${event.venue}, ${event.city}',
                        ),
                        Divider(height: 1, color: line),
                        _DetailRow(
                          icon: Icons.groups_outlined,
                          title: context.tr('Penyelenggara'),
                          body: event.organizer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // About
                    _SectionLabel(context.tr('Tentang Event')),
                    const SizedBox(height: 8),
                    Text(
                      event.description,
                      style: TextStyle(color: ink, height: 1.6, fontSize: 14),
                    ),
                    const SizedBox(height: 20),

                    // Categories
                    _SectionLabel(context.tr('Kategori & Harga')),
                    const SizedBox(height: 10),
                    if (registrationCategory != null)
                      _CategoryRow(
                        category: registrationCategory,
                        registrationPrice: event.registrationPrice,
                        surface: surface,
                        line: line,
                        ink: ink,
                        muted: muted,
                      ),

                    const SizedBox(height: 20),

                    // Route
                    _SectionLabel(context.tr('Rute')),
                    const SizedBox(height: 8),
                    Text(
                      event.routeInfo,
                      style: TextStyle(color: ink, height: 1.6, fontSize: 14),
                    ),
                    const SizedBox(height: 20),

                    // Facilities
                    _InteractiveFacilitiesSection(facilities: event.facilities),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      // ── Bottom CTA ──────────────────────────────────────────────────────
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: surface,
          border: Border(top: BorderSide(color: line)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: event.isPast
                ? _PastEventBar()
                : PrimaryButton(
                    label: context.tr('Daftar Sekarang'),
                    icon: Icons.directions_run_rounded,
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(
                            event: event,
                            user: user,
                            onRegistered: onRegistered,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _CircleBack extends StatelessWidget {
  final bool isDark;
  const _CircleBack({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.black.withValues(alpha: 0.6)
              : Colors.white.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 8,
            ),
          ],
        ),
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 18,
          color: isDark ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.innerSurfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lineOf(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final List<Widget> children;
  const _DetailCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lineOf(context)),
      ),
      child: Column(children: children),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _DetailRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w900,
        color: AppColors.inkOf(context),
        letterSpacing: -0.2,
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final RaceCategory category;
  final int registrationPrice;
  final Color surface;
  final Color line;
  final Color ink;
  final Color muted;

  const _CategoryRow({
    required this.category,
    required this.registrationPrice,
    required this.surface,
    required this.line,
    required this.ink,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final soldOut = category.soldOut;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: soldOut ? AppColors.danger.withValues(alpha: 0.3) : line,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: soldOut ? AppColors.danger : AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      soldOut
                          ? context.tr('Kuota penuh')
                          : context.tr('Sisa {count} slot', {
                              'count': category.remaining,
                            }),
                      style: TextStyle(
                        color: soldOut ? AppColors.danger : muted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            context.money(registrationPrice),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 15.5,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveFacilitiesSection extends StatefulWidget {
  final List<String> facilities;
  const _InteractiveFacilitiesSection({required this.facilities});

  @override
  State<_InteractiveFacilitiesSection> createState() =>
      _InteractiveFacilitiesSectionState();
}

class _InteractiveFacilitiesSectionState
    extends State<_InteractiveFacilitiesSection> {
  int? _selectedIndex;

  List<String> get _facilities {
    return widget.facilities
        .map((label) {
          final lower = label.toLowerCase();
          if (lower.contains('ambulans') || lower == 'medis') {
            return 'Medical station';
          }
          if (lower.contains('bib') && lower.contains('chip')) {
            return 'Nomor BIB';
          }
          return label;
        })
        .toSet()
        .toList();
  }

  static (IconData, Color, String) _metaFor(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('jersey') || lower.contains('kaos')) {
      return (
        Icons.checkroom_rounded,
        const Color(0xFFFF5A1F),
        'Jersey resmi event dengan bahan dry-fit nyaman untuk berlari.',
      );
    }
    if (lower.contains('medali') || lower.contains('medal')) {
      return (
        Icons.military_tech_rounded,
        const Color(0xFFF59E0B),
        'Medali finisher eksklusif diberikan saat mencapai garis finish.',
      );
    }
    if (lower.contains('bib') || lower.contains('timing')) {
      return (
        Icons.confirmation_number_rounded,
        const Color(0xFF3B82F6),
        'Nomor dada (BIB) resmi peserta untuk identifikasi & pencarian foto.',
      );
    }
    if (lower.contains('water') ||
        lower.contains('minum') ||
        lower.contains('hidrasi') ||
        lower.contains('isotoni')) {
      return (
        Icons.water_drop_rounded,
        const Color(0xFF06B6D4),
        'Titik hidrasi air mineral & isotonik tersedia di sepanjang rute.',
      );
    }
    if (lower.contains('foto') || lower.contains('kamera')) {
      return (
        Icons.camera_alt_rounded,
        const Color(0xFF8B5CF6),
        'Dokumentasi fotografer resmi yang dapat dicari lewat nomor BIB.',
      );
    }
    if (lower.contains('medical station') ||
        lower.contains('medis') ||
        lower.contains('p3k') ||
        lower.contains('ambulans')) {
      return (
        Icons.medical_services_rounded,
        const Color(0xFFEF4444),
        'Medical station & P3K siaga penuh di area start, rute, dan finish.',
      );
    }
    if (lower.contains('snack') ||
        lower.contains('buah') ||
        lower.contains('konsumsi') ||
        lower.contains('refreshment')) {
      return (
        Icons.restaurant_rounded,
        const Color(0xFF10B981),
        'Refreshment & buah segar tersedia di area finish untuk pemulihan.',
      );
    }
    if (lower.contains('bag') || lower.contains('titip')) {
      return (
        Icons.backpack_rounded,
        const Color(0xFF6366F1),
        'Layanan penitipan barang aman selama kamu berlari di lintasan.',
      );
    }
    return (
      Icons.verified_rounded,
      AppColors.success,
      'Fasilitas resmi yang sudah termasuk dalam paket pendaftaran.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final inner = AppColors.innerSurfaceOf(context);
    final line = AppColors.lineOf(context);
    final ink = AppColors.inkOf(context);
    final muted = AppColors.mutedOf(context);
    final facilities = _facilities;

    final selectedMeta =
        _selectedIndex != null && _selectedIndex! < facilities.length
        ? _metaFor(facilities[_selectedIndex!])
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _SectionLabel(context.tr('Fasilitas')),
            const Spacer(),
            Text(
              context.tr('Ketuk untuk detail'),
              style: TextStyle(
                fontSize: 11.5,
                color: muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: facilities.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.55,
          ),
          itemBuilder: (context, i) {
            final label = facilities[i];
            final (icon, accent, _) = _metaFor(label);
            final selected = _selectedIndex == i;
            return _FacilityCard(
              label: label,
              icon: icon,
              accent: accent,
              selected: selected,
              surface: surface,
              line: line,
              ink: ink,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedIndex = selected ? null : i);
              },
            );
          },
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: selectedMeta == null
              ? const SizedBox.shrink()
              : Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: inner,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selectedMeta.$2.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: selectedMeta.$2.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          selectedMeta.$1,
                          size: 16,
                          color: selectedMeta.$2,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(facilities[_selectedIndex!]),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.tr(selectedMeta.$3),
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _FacilityCard extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final bool selected;
  final Color surface;
  final Color line;
  final Color ink;
  final VoidCallback onTap;

  const _FacilityCard({
    required this.label,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.surface,
    required this.line,
    required this.ink,
    required this.onTap,
  });

  @override
  State<_FacilityCard> createState() => _FacilityCardState();
}

class _FacilityCardState extends State<_FacilityCard> {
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
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            color: widget.selected
                ? widget.accent.withValues(alpha: 0.12)
                : widget.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.selected ? widget.accent : widget.line,
              width: widget.selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(widget.icon, size: 17, color: widget.accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  context.tr(widget.label),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: widget.ink,
                    height: 1.2,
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

class _PastEventBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final muted = AppColors.mutedOf(context);
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.innerSurfaceOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lineOf(context)),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_clock_rounded, size: 18, color: muted),
            const SizedBox(width: 8),
            Text(
              context.tr('Pendaftaran telah ditutup'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: muted,
                fontSize: 14.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
