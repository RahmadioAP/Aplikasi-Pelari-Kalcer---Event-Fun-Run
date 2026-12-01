import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/interactive_nav_bar.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import 'organizer_event_details_sheet.dart';
import '../profile/profile_tab.dart';

class OrganizerShell extends StatefulWidget {
  final SessionUser user;
  const OrganizerShell({super.key, required this.user});

  @override
  State<OrganizerShell> createState() => _OrganizerShellState();
}

class _OrganizerShellState extends State<OrganizerShell> {
  int _index = 0;
  late SessionUser _user;
  late Future<List<RunEvent>> _events;
  RunEvent? _editingEvent;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _events = _loadEvents();
  }

  Future<List<RunEvent>> _loadEvents() {
    final repo = context.read<PelariKalcerRepository>();
    return repo.getOrganizerEvents(
      organizerEmail: _user.email,
      organizerName: _user.name,
    );
  }

  void _refresh() {
    final events = _loadEvents();
    setState(() {
      _events = events;
    });
  }

  void _editEvent(RunEvent event) {
    setState(() {
      _editingEvent = event;
      _index = 1;
    });
  }

  Future<void> _deleteEvent(RunEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Hapus event?')),
        content: Text(
          context.tr(
            'Yakin ingin menghapus event {name}? Event yang memiliki peserta atau foto tidak dapat dihapus.',
            {'name': event.name},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('Batal')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(context.tr('Hapus')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await context.read<PelariKalcerRepository>().deleteEvent(
        organizerEmail: _user.email,
        organizerName: _user.name,
        eventId: event.id,
      );
      if (!mounted) return;
      showSnack(context, context.tr('Event berhasil dihapus.'));
      _refresh();
    } catch (error) {
      if (mounted) showSnack(context, errorMessage(error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          _OrganizerDashboard(
            user: _user,
            events: _events,
            onRefresh: _refresh,
            onEdit: _editEvent,
            onDelete: _deleteEvent,
          ),
          _CreateEventPage(
            key: ValueKey(_editingEvent?.id ?? 'new-event'),
            user: _user,
            event: _editingEvent,
            onSaved: () {
              _refresh();
              setState(() {
                _editingEvent = null;
                _index = 0;
              });
            },
          ),
          ProfileTab(
            user: _user,
            onProfileUpdated: (user) => setState(() => _user = user),
          ),
        ],
      ),
      bottomNavigationBar: InteractiveNavBar(
        currentIndex: _index,
        onTap: (value) => setState(() => _index = value),
        items: [
          InteractiveNavItem(
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            label: context.tr('Dashboard'),
          ),
          InteractiveNavItem(
            icon: Icons.add_circle_outline_rounded,
            activeIcon: Icons.add_circle_rounded,
            label: context.tr('Buat Event'),
          ),
          InteractiveNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: context.tr('Profile'),
          ),
        ],
      ),
    );
  }
}

class _OrganizerDashboard extends StatelessWidget {
  final SessionUser user;
  final Future<List<RunEvent>> events;
  final VoidCallback onRefresh;
  final ValueChanged<RunEvent> onEdit;
  final Future<void> Function(RunEvent) onDelete;

  const _OrganizerDashboard({
    required this.user,
    required this.events,
    required this.onRefresh,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PelariKalcerLogo(size: 28),
            const SizedBox(height: 16),
            Text(
              context.tr('Halo, {name}', {'name': user.name.split(' ').first}),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('Penyelenggara'),
              style: TextStyle(color: AppColors.mutedOf(context)),
            ),
            const SizedBox(height: 20),
            FutureBuilder<List<RunEvent>>(
              future: events,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return MessageView(
                    icon: Icons.error_outline_rounded,
                    text: errorMessage(snapshot.error!),
                  );
                }
                final data = snapshot.data ?? [];
                if (data.isEmpty) {
                  return MessageView(
                    icon: Icons.event_outlined,
                    text: context.tr(
                      'Belum ada event.\nBuat event pertama Anda.',
                    ),
                  );
                }
                return Column(
                  children: data
                      .map(
                        (event) => Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.lineOf(context),
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _showOrganizerEventDetails(
                                context,
                                event,
                                onEdit,
                                onDelete,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.event_rounded,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            event.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${event.city} • ${event.venue}',
                                            style: TextStyle(
                                              color: AppColors.mutedOf(context),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

void _showOrganizerEventDetails(
  BuildContext context,
  RunEvent event,
  ValueChanged<RunEvent> onEdit,
  Future<void> Function(RunEvent) onDelete,
) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrganizerEventDetailsPage(
        event: event,
        onEdit: onEdit,
        onDelete: onDelete,
      ),
    ),
  );
}

class _CreateEventPage extends StatefulWidget {
  final SessionUser user;
  final RunEvent? event;
  final VoidCallback onSaved;

  const _CreateEventPage({
    super.key,
    required this.user,
    required this.onSaved,
    this.event,
  });

  @override
  State<_CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<_CreateEventPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _venue = TextEditingController();
  final _route = TextEditingController();
  final _categoryName = TextEditingController(text: 'Fun Run');
  final _distance = TextEditingController(text: '5');
  final _price = TextEditingController(text: '150000');
  final _quota = TextEditingController(text: '500');
  final _photoSpots = TextEditingController(text: 'Start, Rute, Finish');
  DateTime _date = DateTime.now().add(const Duration(days: 30));
  TimeOfDay _startTime = const TimeOfDay(hour: 6, minute: 0);
  String _imageUrl = 'assets/images/fun_run/fun_run_01.jpg';
  final Set<String> _facilities = {
    'Medical station',
    'Nomor BIB',
    'Foto dokumentasi',
  };
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    if (event == null) return;

    _name.text = event.name;
    _description.text = event.description;
    _city.text = event.city;
    _venue.text = event.venue;
    _route.text = event.routeInfo;
    _photoSpots.text = event.photoSpots.join(', ');
    _date = event.date;
    _startTime = TimeOfDay.fromDateTime(event.date);
    _imageUrl = event.imageUrl;
    _facilities
      ..clear()
      ..addAll(event.facilities);
    if (event.categories.isNotEmpty) {
      final category = event.categories.first;
      _categoryName.text = category.name;
      _distance.text = '${category.distanceKm}';
      _price.text = '${category.price}';
      _quota.text = '${category.quota}';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _city.dispose();
    _venue.dispose();
    _route.dispose();
    _categoryName.dispose();
    _distance.dispose();
    _price.dispose();
    _quota.dispose();
    _photoSpots.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final firstDate = widget.event?.isPast == true
        ? DateTime(widget.event!.date.year, widget.event!.date.month, 1)
        : DateTime(today.year, today.month, today.day);
    final value = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: firstDate,
      lastDate: DateTime(today.year, today.month, today.day + 730),
    );
    if (value != null) {
      setState(() {
        _date = DateTime(
          value.year,
          value.month,
          value.day,
          _startTime.hour,
          _startTime.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final value = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );
    if (value != null) {
      setState(() {
        _startTime = value;
        _date = DateTime(
          _date.year,
          _date.month,
          _date.day,
          value.hour,
          value.minute,
        );
      });
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;

    final distance = double.tryParse(
      _distance.text.trim().replaceAll(',', '.'),
    );
    final price = int.tryParse(_price.text.trim());
    final quota = int.tryParse(_quota.text.trim());
    if (distance == null || distance <= 0) {
      showSnack(
        context,
        context.tr('Jarak event harus lebih dari 0 km.'),
        error: true,
      );
      return;
    }
    if (price == null || price < 0) {
      showSnack(
        context,
        context.tr('Harga pendaftaran tidak valid.'),
        error: true,
      );
      return;
    }
    if (quota == null || quota <= 0) {
      showSnack(
        context,
        context.tr('Kuota peserta harus lebih dari 0.'),
        error: true,
      );
      return;
    }
    final fallbackPhotoSpots = _photoSpots.text
        .split(',')
        .map((spot) => spot.trim())
        .where((spot) => spot.isNotEmpty)
        .toSet()
        .toList();
    final routePoints = routePointsFromInfo(_route.text);
    final photoSpots = routePoints.isNotEmpty
        ? routePoints
        : fallbackPhotoSpots;
    if (photoSpots.isEmpty) {
      showSnack(
        context,
        context.tr('Minimal satu titik foto harus diisi.'),
        error: true,
      );
      return;
    }
    final today = DateTime.now();
    final selectedDate = DateTime(_date.year, _date.month, _date.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    final originalDate = widget.event?.date;
    final keepingOriginalPastDate =
        originalDate != null &&
        selectedDate ==
            DateTime(originalDate.year, originalDate.month, originalDate.day);
    if (selectedDate.isBefore(todayDate) && !keepingOriginalPastDate) {
      showSnack(
        context,
        context.tr('Tanggal event tidak boleh sudah lewat.'),
        error: true,
      );
      return;
    }

    final existingCategories = widget.event?.categories ?? const [];
    if (existingCategories.isNotEmpty &&
        quota < existingCategories.first.registered) {
      showSnack(
        context,
        context.tr('Kuota tidak boleh kurang dari jumlah peserta terdaftar.'),
        error: true,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final event = RunEvent(
        id: widget.event?.id ?? '',
        name: _name.text.trim(),
        description: _description.text.trim(),
        imageUrl: _imageUrl,
        date: _date,
        city: _city.text.trim(),
        venue: _venue.text.trim(),
        organizer: widget.user.name,
        routeInfo: _route.text.trim(),
        facilities: _facilities.toList(),
        photoSpots: photoSpots,
        categories: [
          RaceCategory(
            id: existingCategories.isEmpty
                ? 'category-1'
                : existingCategories.first.id,
            name: _categoryName.text.trim().isEmpty
                ? '${_distance.text.trim()}K'
                : _categoryName.text.trim(),
            distanceKm: distance,
            price: price,
            quota: quota,
            registered: existingCategories.isEmpty
                ? 0
                : existingCategories.first.registered,
          ),
          ...existingCategories
              .skip(1)
              .map(
                (category) => RaceCategory(
                  id: category.id,
                  name: category.name,
                  distanceKm: category.distanceKm,
                  price: category.price,
                  quota: category.quota,
                  registered: category.registered,
                ),
              ),
        ],
      );
      final repository = context.read<PelariKalcerRepository>();
      if (widget.event == null) {
        await repository.createEvent(
          organizerEmail: widget.user.email,
          organizerName: widget.user.name,
          event: event,
        );
      } else {
        await repository.updateEvent(
          organizerEmail: widget.user.email,
          organizerName: widget.user.name,
          event: event,
        );
      }
      if (!mounted) return;
      showSnack(
        context,
        context.tr(
          widget.event == null
              ? 'Event berhasil dibuat dan tampil untuk pelari.'
              : 'Event berhasil diperbarui dan tampil untuk pelari.',
        ),
      );
      widget.onSaved();
      if (widget.event == null) _resetForm();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              context.tr(
                widget.event == null ? 'Buat Event Baru' : 'Edit Event',
              ),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            _field(_name, 'Nama event'),
            _field(_description, 'Deskripsi', maxLines: 3),
            _field(_city, 'Kota'),
            _field(_venue, 'Lokasi / venue'),
            _field(_route, 'Informasi rute', maxLines: 3),
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 4, bottom: 12),
              child: Text(
                context.tr(
                  'Pisahkan titik rute dengan tanda panah (→) agar menjadi pilihan lokasi foto.',
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedOf(context),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_rounded),
                    label: Text(
                      '${_date.day.toString().padLeft(2, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.year}',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded),
                    label: Text(
                      '${_startTime.hour.toString().padLeft(2, '0')}:${_startTime.minute.toString().padLeft(2, '0')} WIB',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _coverPicker(),
            const SizedBox(height: 12),
            _facilitySelector(),
            const SizedBox(height: 12),
            _field(
              _photoSpots,
              'Titik foto cadangan (jika rute tidak memakai panah)',
              maxLines: 2,
              isRequired: false,
            ),
            _field(_categoryName, 'Nama kategori'),
            _field(_distance, 'Jarak (km)', number: true),
            _field(_price, 'Harga pendaftaran', number: true),
            _field(_quota, 'Kuota peserta', number: true),
            const SizedBox(height: 16),
            PrimaryButton(
              label: context.tr(
                widget.event == null
                    ? 'Publikasikan Event'
                    : 'Simpan perubahan',
              ),
              loading: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  void _resetForm() {
    _name.clear();
    _description.clear();
    _city.clear();
    _venue.clear();
    _route.clear();
    _categoryName.text = 'Fun Run';
    _distance.text = '5';
    _price.text = '150000';
    _quota.text = '500';
    _photoSpots.text = 'Start, Rute, Finish';
    setState(() {
      _date = DateTime.now().add(const Duration(days: 30));
      _startTime = const TimeOfDay(hour: 6, minute: 0);
      _imageUrl = 'assets/images/fun_run/fun_run_01.jpg';
      _facilities
        ..clear()
        ..addAll(const ['Medical station', 'Nomor BIB', 'Foto dokumentasi']);
    });
  }

  Future<void> _pickCoverImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _imageUrl = picked.path);
  }

  Widget _facilitySelector() {
    const facilities = [
      'Medical station',
      'Nomor BIB',
      'Foto dokumentasi',
      'Water station',
      'Jersey eksklusif',
      'Medali finisher',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('Fasilitas'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lineOf(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Pilih fasilitas yang tersedia untuk peserta.'),
                style: TextStyle(
                  color: AppColors.mutedOf(context),
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = (constraints.maxWidth - 8) / 2;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final facility in facilities)
                        SizedBox(
                          width: itemWidth,
                          child: _facilityOption(facility),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _facilityOption(String facility) {
    final selected = _facilities.contains(facility);
    final icon = switch (facility) {
      'Medical station' => Icons.medical_services_outlined,
      'Nomor BIB' => Icons.badge_outlined,
      'Foto dokumentasi' => Icons.photo_camera_outlined,
      'Water station' => Icons.water_drop_outlined,
      'Jersey eksklusif' => Icons.checkroom_outlined,
      'Medali finisher' => Icons.workspace_premium_outlined,
      _ => Icons.check_circle_outline_rounded,
    };

    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : AppColors.innerSurfaceOf(context),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => setState(() {
          if (selected) {
            _facilities.remove(facility);
          } else {
            _facilities.add(facility);
          }
        }),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.lineOf(context),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? AppColors.primary
                    : AppColors.mutedOf(context),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  context.tr(facility),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.inkOf(context),
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 17,
                color: selected
                    ? AppColors.primary
                    : AppColors.mutedOf(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coverPicker() {
    const covers = [
      'assets/images/fun_run/fun_run_01.jpg',
      'assets/images/fun_run/fun_run_02.jpg',
      'assets/images/fun_run/fun_run_03.jpg',
      'assets/images/fun_run/fun_run_04.jpg',
      'assets/images/fun_run/fun_run_05.jpg',
      'assets/images/fun_run/fun_run_06.jpg',
      'assets/images/fun_run/fun_run_07.jpg',
      'assets/images/fun_run/fun_run_08.jpg',
      'assets/images/fun_run/fun_run_09.jpg',
      'assets/images/fun_run/fun_run_10.jpg',
      'assets/images/fun_run/fun_run_11.jpg',
      'assets/images/fun_run/fun_run_12.jpg',
      'assets/images/fun_run/fun_run_13.jpg',
      'assets/images/fun_run/fun_run_14.jpg',
      'assets/images/fun_run/fun_run_15.jpg',
      'assets/images/fun_run/fun_run_16.jpg',
      'assets/images/fun_run/fun_run_17.jpg',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('Sampul event'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: covers.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              if (index == 0) {
                final selected = !_imageUrl.startsWith('assets/');
                return GestureDetector(
                  onTap: _pickCoverImage,
                  child: Container(
                    width: 124,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.primary : AppColors.line,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (selected)
                          Image.file(File(_imageUrl), fit: BoxFit.cover)
                        else
                          Container(
                            color: AppColors.innerSurfaceOf(context),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: AppColors.muted,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  context.tr('Unggah gambar'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (selected)
                          const Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: EdgeInsets.all(5),
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }

              final coverIndex = index - 1;
              final cover = covers[coverIndex];
              final selected = _imageUrl == cover;
              return GestureDetector(
                onTap: () => setState(() => _imageUrl = cover),
                child: Container(
                  width: 124,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.line,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(cover, fit: BoxFit.cover),
                      if (selected)
                        const Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(
                              Icons.check_circle_rounded,
                              color: Colors.white,
                              size: 18,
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
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    bool number = false,
    bool isRequired = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: context.tr(label)),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (isRequired && text.isEmpty) {
            return context.tr('{label} wajib diisi', {
              'label': context.tr(label),
            });
          }
          if (number &&
              label == 'Jarak (km)' &&
              double.tryParse(text.replaceAll(',', '.')) == null) {
            return context.tr('{label} harus berupa angka', {
              'label': context.tr(label),
            });
          }
          if (number && label != 'Jarak (km)' && int.tryParse(text) == null) {
            return context.tr('{label} harus berupa angka', {
              'label': context.tr(label),
            });
          }
          return null;
        },
      ),
    );
  }
}
