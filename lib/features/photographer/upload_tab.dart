import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_config.dart';
import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/searchable_event_dropdown.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import 'camera_screen.dart';
import 'photographer_cubit.dart';

class UploadTab extends StatefulWidget {
  final SessionUser user;
  final VoidCallback onUploaded;

  /// Foto yang sudah diambil via kamera (dari PhotographerShell) dan belum diunggah.
  final List<File> pendingCameraFiles;

  /// Dipanggil setelah [pendingCameraFiles] diproses sehingga shell bisa menghapusnya.
  final VoidCallback onCameraFilesConsumed;

  const UploadTab({
    super.key,
    required this.user,
    required this.onUploaded,
    this.pendingCameraFiles = const [],
    required this.onCameraFilesConsumed,
  });

  @override
  State<UploadTab> createState() => _UploadTabState();
}

class _UploadTabState extends State<UploadTab> {
  static final List<String> _sampleGalleryAssets = List.generate(
    17,
    (i) =>
        'assets/images/fun_run/fun_run_${(i + 1).toString().padLeft(2, '0')}.jpg',
    growable: false,
  );
  static const _sampleGalleryPreferencePrefix =
      'pelari_kalcer_fun_run_gallery_';

  late final Future<List<RunEvent>> _events = context
      .read<PelariKalcerRepository>()
      .getEvents();
  final _bibs = TextEditingController();
  final _price = TextEditingController(text: '${AppConfig.defaultPhotoPrice}');
  final _picker = ImagePicker();
  RunEvent? _event;
  String? _spot;
  List<XFile> _files = [];
  bool _uploading = false;
  int _done = 0;

  @override
  void initState() {
    super.initState();
    // Jika shell mengirimkan foto kamera, langsung pakai.
    _consumePendingCameraFiles();
  }

  @override
  void didUpdateWidget(covariant UploadTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pendingCameraFiles != oldWidget.pendingCameraFiles &&
        widget.pendingCameraFiles.isNotEmpty) {
      _consumePendingCameraFiles();
    }
  }

  void _consumePendingCameraFiles() {
    final pending = widget.pendingCameraFiles;
    if (pending.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _files = pending.map((f) => XFile(f.path)).toList();
          });
          widget.onCameraFilesConsumed();
          showSnack(
            context,
            context.tr('{count} foto dari kamera siap diunggah.', {
              'count': pending.length,
            }),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _bibs.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    int addedCount;
    try {
      addedCount = await _addSamplePhotosToDeviceGallery();
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          context.tr('Tidak bisa menambahkan foto contoh ke galeri: {error}', {
            'error': errorMessage(e),
          }),
          error: true,
        );
      }
      return;
    }

    try {
      final picked = await _picker.pickMultiImage(imageQuality: 85);
      if (!mounted) return;
      if (picked.isNotEmpty) setState(() => _files = picked);
      if (addedCount > 0) {
        showSnack(
          context,
          context.tr('{count} foto contoh ditambahkan ke galeri perangkat.', {
            'count': addedCount,
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          context.tr('Tidak bisa membuka galeri: {error}', {
            'error': errorMessage(e),
          }),
          error: true,
        );
      }
    }
  }

  Future<int> _addSamplePhotosToDeviceGallery() async {
    final preferences = await SharedPreferences.getInstance();
    var addedCount = 0;
    for (var index = 0; index < _sampleGalleryAssets.length; index++) {
      final preferenceKey = '$_sampleGalleryPreferencePrefix${index + 1}';
      if (preferences.getBool(preferenceKey) ?? false) continue;

      final data = await rootBundle.load(_sampleGalleryAssets[index]);
      final name =
          'pelari_kalcer_fun_run_${(index + 1).toString().padLeft(2, '0')}';
      await Gal.putImageBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        name: name,
      );
      if (!await preferences.setBool(preferenceKey, true)) {
        throw StateError('Gagal menyimpan status foto contoh.');
      }
      addedCount++;
    }
    return addedCount;
  }

  Future<void> _openCamera() async {
    final result = await Navigator.push<List<File>>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const CameraScreen(),
      ),
    );
    if (result != null && result.isNotEmpty && mounted) {
      setState(() {
        _files = result.map((f) => XFile(f.path)).toList();
      });
      showSnack(
        context,
        context.tr('{count} foto dari kamera siap diunggah.', {
          'count': result.length,
        }),
      );
    }
  }

  List<String> _parseBibs() => _bibs.text
      .split(RegExp(r'[,\s]+'))
      .map((e) => e.replaceAll(RegExp(r'[^0-9]'), ''))
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();

  Future<void> _upload() async {
    final event = _event;
    final spot = _spot;
    final price = int.tryParse(_price.text.trim()) ?? 0;
    if (event == null || spot == null) {
      showSnack(context, 'Pilih event dan titik lokasi dulu.', error: true);
      return;
    }
    if (_files.isEmpty) {
      showSnack(context, 'Pilih minimal satu foto.', error: true);
      return;
    }
    if (price < AppConfig.minPhotoPrice || price > AppConfig.maxPhotoPrice) {
      showSnack(
        context,
        context.tr('Harga harus antara {min} dan {max}.', {
          'min': context.money(AppConfig.minPhotoPrice),
          'max': context.money(AppConfig.maxPhotoPrice),
        }),
        error: true,
      );
      return;
    }
    final repo = context.read<PelariKalcerRepository>();
    final cubit = context.read<PhotographerCubit>();
    final bibs = _parseBibs();
    setState(() {
      _uploading = true;
      _done = 0;
    });
    try {
      for (final f in _files) {
        await repo.uploadPhoto(
          photographerEmail: widget.user.email,
          photographerName: widget.user.name,
          event: event,
          filePath: f.path,
          spot: spot,
          bibs: bibs,
          price: price,
        );
        if (mounted) setState(() => _done++);
      }
      if (!mounted) return;
      final n = _files.length;
      setState(() {
        _files = [];
        _uploading = false;
      });
      showSnack(
        context,
        context.tr('{count} foto berhasil diunggah.', {'count': n}),
      );
      cubit.load();
      widget.onUploaded();
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        showSnack(context, errorMessage(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<RunEvent>>(
        future: _events,
        builder: (context, snap) {
          final events = snap.data ?? const <RunEvent>[];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                context.tr('Unggah foto'),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(
                    alpha: AppColors.isDark(context) ? 0.14 : 0.08,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Etika fotografer: potret hanya di area publik event, jangan unggah foto yang merendahkan, dan hormati permintaan pelari untuk menyembunyikan foto.',
                        ),
                        style: TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SearchableEventDropdown(
                events: events,
                selectedEvent: _event,
                onSelected: (e) => setState(() {
                  _event = e;
                  _spot = null;
                }),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final photoLocations =
                      _event?.photoLocations ?? const <String>[];
                  final menuHeightLimit =
                      (MediaQuery.sizeOf(context).height * .22)
                          .clamp(120.0, 180.0)
                          .toDouble();
                  final menuHeight = (photoLocations.length * 48.0 + 16)
                      .clamp(64.0, menuHeightLimit)
                      .toDouble();

                  return SizedBox(
                    key: const ValueKey('upload-location-field'),
                    width: constraints.maxWidth,
                    height: 56,
                    child: FormField<String>(
                      key: ValueKey(_event?.id),
                      initialValue: _spot,
                      builder: (field) => InputDecorator(
                        isEmpty: field.value == null,
                        decoration: fieldDecoration(
                          'Titik lokasi foto',
                          icon: Icons.place_outlined,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: field.value,
                            isExpanded: true,
                            isDense: true,
                            itemHeight: 48,
                            menuWidth: constraints.maxWidth - 40,
                            borderRadius: BorderRadius.circular(20),
                            dropdownColor: AppColors.isDark(context)
                                ? AppColors.darkSurface
                                : AppColors.paper,
                            menuMaxHeight: menuHeight,
                            items: [
                              for (final spot in photoLocations)
                                DropdownMenuItem(
                                  value: spot,
                                  child: Text(
                                    spot,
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
                  );
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bibs,
                keyboardType: TextInputType.text,
                decoration: fieldDecoration(
                  'Nomor BIB di foto',
                  icon: Icons.tag,
                  hint: 'contoh: 1001, 1007',
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  context.tr(
                    'Pisahkan dengan koma. Tag ini dipakai pelari untuk menemukan foto.',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedOf(context),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: fieldDecoration(
                  'Harga per foto (Rp)',
                  icon: Icons.sell_outlined,
                ),
              ),
              const SizedBox(height: 16),

              // ── Tombol pilih sumber foto ──────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading ? null : _openCamera,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(context.tr('Kamera')),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _uploading ? null : _pick,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(context.tr('Galeri')),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_files.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  context.tr('{count} foto dipilih', {'count': _files.length}),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedOf(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _files.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: NetImage(_files[i].path, width: 84, height: 84),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: _uploading
                    ? context.tr('Mengunggah {done}/{count}', {
                        'done': _done,
                        'count': _files.length,
                      })
                    : (_files.isEmpty
                          ? 'Unggah'
                          : context.tr('Unggah {count} foto', {
                              'count': _files.length,
                            })),
                icon: Icons.cloud_upload_outlined,
                loading: _uploading,
                onPressed: _upload,
              ),
            ],
          );
        },
      ),
    );
  }
}
