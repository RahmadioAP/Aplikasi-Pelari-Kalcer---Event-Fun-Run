import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';

class OrganizerEventDetailsPage extends StatelessWidget {
  final RunEvent event;
  final ValueChanged<RunEvent> onEdit;
  final Future<void> Function(RunEvent) onDelete;

  const OrganizerEventDetailsPage({
    super.key,
    required this.event,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.mutedOf(context);
    final eventTime = TimeOfDay.fromDateTime(event.date).format(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Detail event'))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: NetImage(
                      event.imageUrl,
                      width: double.infinity,
                      height: 190,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    event.name,
                    style: TextStyle(
                      color: AppColors.inkOf(context),
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _detailSection(
                    context,
                    'Tanggal dan waktu',
                    Text(
                      '${context.fullDate(event.date)} • $eventTime',
                      style: TextStyle(color: muted),
                    ),
                  ),
                  _detailSection(
                    context,
                    'Lokasi',
                    Text(
                      '${event.venue}, ${event.city}',
                      style: TextStyle(color: muted),
                    ),
                  ),
                  _detailSection(
                    context,
                    'Deskripsi',
                    Text(
                      event.description.isEmpty
                          ? context.tr('Belum ada deskripsi.')
                          : event.description,
                      style: TextStyle(color: muted, height: 1.4),
                    ),
                  ),
                  _detailSection(
                    context,
                    'Informasi rute',
                    Text(
                      event.routeInfo.isEmpty
                          ? context.tr('Belum ada informasi rute.')
                          : event.routeInfo,
                      style: TextStyle(color: muted, height: 1.4),
                    ),
                  ),
                  _detailSection(
                    context,
                    'Fasilitas',
                    _detailChips(context, event.facilities),
                  ),
                  _detailSection(
                    context,
                    'Titik foto',
                    _detailChips(context, event.photoSpots),
                  ),
                  _detailSection(
                    context,
                    'Kategori dan kuota',
                    Column(
                      children: event.categories
                          .map(
                            (category) => Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.innerSurfaceOf(context),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${category.name} • ${category.distanceKm} km',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${context.money(category.price)} • '
                                    '${context.tr('Terdaftar {registered} dari {quota}', {'registered': category.registered, 'quota': category.quota})}',
                                    style: TextStyle(
                                      color: AppColors.mutedOf(context),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onEdit(event);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(context.tr('Ubah event')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(context);
                        await onDelete(event);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text(context.tr('Hapus event')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailSection(BuildContext context, String label, Widget content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(label),
            style: TextStyle(
              color: AppColors.inkOf(context),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          content,
        ],
      ),
    );
  }

  Widget _detailChips(BuildContext context, List<String> values) {
    if (values.isEmpty) {
      return Text(
        context.tr('Belum ada data.'),
        style: TextStyle(color: AppColors.mutedOf(context)),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values
          .map(
            (value) => Chip(
              label: Text(context.tr(value)),
              visualDensity: VisualDensity.compact,
            ),
          )
          .toList(),
    );
  }
}
