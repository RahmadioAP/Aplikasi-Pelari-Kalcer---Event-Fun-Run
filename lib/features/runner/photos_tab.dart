import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_config.dart';
import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/searchable_event_dropdown.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import 'my_photos_screen.dart';
import 'photo_detail_screen.dart';
import 'runner_cubits.dart';

class PhotosTab extends StatelessWidget {
  final SessionUser user;
  const PhotosTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (c) =>
          PhotoSearchCubit(c.read<PelariKalcerRepository>(), user.email),
      child: _PhotosView(user: user),
    );
  }
}

class _PhotosView extends StatefulWidget {
  final SessionUser user;
  const _PhotosView({required this.user});

  @override
  State<_PhotosView> createState() => _PhotosViewState();
}

class _PhotosViewState extends State<_PhotosView> {
  late final Future<List<RunEvent>> _events = context
      .read<PelariKalcerRepository>()
      .getEvents();
  final _bib = TextEditingController();
  RunEvent? _event;
  String? _spot;
  final Set<String> _selected = {};
  bool _buying = false;

  @override
  void dispose() {
    _bib.dispose();
    super.dispose();
  }

  void _search() {
    final e = _event;
    if (e == null) {
      showSnack(context, context.tr('Pilih event dulu.'), error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(_selected.clear);
    context.read<PhotoSearchCubit>().search(
      event: e.id,
      bibNumber: _bib.text.trim(),
      spotName: _spot ?? '',
    );
  }

  Future<void> _buySelected(List<EventPhoto> all) async {
    final chosen = all
        .where((p) => _selected.contains(p.id) && !p.purchased)
        .toList();
    if (chosen.isEmpty) return;
    final total = chosen.fold<int>(0, (s, p) => s + p.price);
    final repo = context.read<PelariKalcerRepository>();
    final cubit = context.read<PhotoSearchCubit>();
    final method = await showPaymentSheet(
      context,
      title: context.tr('Beli {count} foto', {'count': chosen.length}),
      total: total,
    );
    if (method == null || !mounted) return;
    setState(() => _buying = true);
    try {
      await repo.buyPhotos(
        userEmail: widget.user.email,
        photos: chosen,
        paymentMethod: method,
      );
      if (!mounted) return;
      setState(() {
        _selected.clear();
        _buying = false;
      });
      showSnack(
        context,
        context.tr('{count} foto berhasil dibeli. Lihat di "Foto saya".', {
          'count': chosen.length,
        }),
      );
      cubit.load();
    } catch (e) {
      if (mounted) {
        setState(() => _buying = false);
        showSnack(context, errorMessage(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PhotoSearchCubit>();
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Cari Foto Kalcermu'),
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MyPhotosScreen(user: widget.user),
                    ),
                  ),
                  icon: const Icon(Icons.collections_outlined, size: 18),
                  label: Text(context.tr('Foto saya')),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: FutureBuilder<List<RunEvent>>(
              future: _events,
              builder: (context, snap) {
                final events = snap.data ?? const <RunEvent>[];
                return Column(
                  children: [
                    SearchableEventDropdown(
                      events: events,
                      selectedEvent: _event,
                      onSelected: (e) => setState(() {
                        _event = e;
                        _spot = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const fieldHeight = 56.0;
                        final photoSpots = (_event?.photoLocations ?? const [])
                            .map((spot) => spot.trim())
                            .where((spot) => spot.isNotEmpty)
                            .toSet()
                            .toList();
                        final menuHeightLimit =
                            (MediaQuery.sizeOf(context).height * .22)
                                .clamp(120.0, 180.0)
                                .toDouble();
                        final locationMenuHeight =
                            ((photoSpots.length + 1) * 48.0 + 16)
                                .clamp(64.0, menuHeightLimit)
                                .toDouble();
                        final bibField = SizedBox(
                          height: fieldHeight,
                          child: TextField(
                            controller: _bib,
                            keyboardType: TextInputType.number,
                            decoration: fieldDecoration(
                              'Nomor BIB',
                              icon: Icons.tag,
                            ),
                            onSubmitted: (_) => _search(),
                          ),
                        );
                        final locationField = SizedBox(
                          height: fieldHeight,
                          child: FormField<String>(
                            key: ValueKey(_event?.id),
                            initialValue: _spot,
                            builder: (field) => InputDecorator(
                              isEmpty: field.value == null,
                              decoration: InputDecoration(
                                enabled: _event != null,
                                prefixIcon: const Icon(Icons.place_outlined),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 16,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: LayoutBuilder(
                                  builder: (context, constraints) =>
                                      DropdownButton<String>(
                                        value: field.value,
                                        isExpanded: true,
                                        isDense: true,
                                        itemHeight: 48,
                                        menuWidth: constraints.maxWidth + 32,
                                        borderRadius: BorderRadius.circular(20),
                                        dropdownColor: AppColors.isDark(context)
                                            ? AppColors.darkSurface
                                            : AppColors.paper,
                                        menuMaxHeight: locationMenuHeight,
                                        hint: Text(
                                          context.tr(
                                            _event == null
                                                ? 'Pilih event dulu.'
                                                : 'Lokasi',
                                          ),
                                          style: TextStyle(
                                            color: AppColors.mutedOf(context),
                                          ),
                                        ),
                                        items: [
                                          if (_event != null)
                                            DropdownMenuItem(
                                              value: '',
                                              child: Text(context.tr('Semua')),
                                            ),
                                          for (final s in photoSpots)
                                            DropdownMenuItem(
                                              value: s,
                                              child: Text(
                                                s,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                        onChanged: _event == null
                                            ? null
                                            : (value) {
                                                field.didChange(value);
                                                setState(() => _spot = value);
                                              },
                                      ),
                                ),
                              ),
                            ),
                          ),
                        );

                        if (constraints.maxWidth < 340) {
                          return Column(
                            children: [
                              bibField,
                              const SizedBox(height: 10),
                              locationField,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: bibField),
                            const SizedBox(width: 10),
                            Expanded(child: locationField),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: PrimaryButton(
                        label: context.tr('Cari foto'),
                        icon: Icons.search,
                        onPressed: _search,
                        borderRadius: 22,
                      ),
                    ),
                    if (AppConfig.useMock)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          context.tr(
                            'Mode demo: pilih "Pelari Kalcer Season Opening Run" lalu coba BIB 1001.',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedOf(context),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: BlocBuilder<PhotoSearchCubit, Load<List<EventPhoto>>>(
              builder: (context, s) {
                if (!cubit.hasSearched) {
                  return MessageView(
                    icon: Icons.image_search,
                    text: context.tr(
                      'Pilih event dan masukkan nomor BIB-mu untuk menemukan foto larimu.',
                    ),
                  );
                }
                return loadView<List<EventPhoto>>(
                  s,
                  onRetry: cubit.load,
                  isEmpty: (d) => d.isEmpty,
                  emptyText: context.tr(
                    'Foto belum ditemukan.\nFotografer mungkin belum mengunggah. Coba lagi nanti atau ubah BIB/lokasi.',
                  ),
                  emptyIcon: Icons.photo_outlined,
                  builder: (photos) => _grid(photos),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(List<EventPhoto> photos) {
    final chosen = photos
        .where((p) => _selected.contains(p.id) && !p.purchased)
        .toList();
    final total = chosen.fold<int>(0, (s, p) => s + p.price);
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .85,
            ),
            itemCount: photos.length,
            itemBuilder: (_, i) {
              final p = photos[i];
              final sel = _selected.contains(p.id);
              return GestureDetector(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PhotoDetailScreen(photo: p, user: widget.user),
                    ),
                  );
                  if (mounted) context.read<PhotoSearchCubit>().load();
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(p.imageUrl),
                      if (!p.purchased)
                        const Positioned.fill(child: WatermarkOverlay()),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.transparent, Colors.black87],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          child: Text(
                            p.purchased
                                ? context.tr('Dimiliki')
                                : context.money(p.price),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      if (!p.purchased)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: () => setState(() {
                              if (sel) {
                                _selected.remove(p.id);
                              } else {
                                _selected.add(p.id);
                              }
                            }),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: sel ? AppColors.primary : Colors.black38,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                sel ? Icons.check : Icons.add,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (chosen.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              border: Border(top: BorderSide(color: AppColors.lineOf(context))),
            ),
            child: PrimaryButton(
              label: context.tr('Beli {count} foto • {amount}', {
                'count': chosen.length,
                'amount': context.money(total),
              }),
              loading: _buying,
              onPressed: () => _buySelected(photos),
            ),
          ),
      ],
    );
  }
}
