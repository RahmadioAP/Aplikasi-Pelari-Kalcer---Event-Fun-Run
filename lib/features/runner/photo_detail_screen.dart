import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';

class PhotoDetailScreen extends StatefulWidget {
  final EventPhoto photo;
  final SessionUser user;
  const PhotoDetailScreen({super.key, required this.photo, required this.user});

  @override
  State<PhotoDetailScreen> createState() => _PhotoDetailScreenState();
}

class _PhotoDetailScreenState extends State<PhotoDetailScreen> {
  late bool _purchased = widget.photo.purchased;
  bool _busy = false;

  Future<void> _hidePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('Sembunyikan foto saya')),
        content: Text(
          context.tr(
            'Foto ini akan disembunyikan dari hasil pencarian semua pelari. Permintaan ini tidak dapat dibatalkan dari aplikasi.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(context.tr('Sembunyikan')),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await context.read<PelariKalcerRepository>().reportPhoto(
        userEmail: widget.user.email,
        photoId: widget.photo.id,
        reason: PhotoReportReasons.hideMe,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, context.tr('Foto berhasil disembunyikan.'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorMessage(e), error: true);
      }
    }
  }

  Future<void> _buy() async {
    final p = widget.photo;
    final repo = context.read<PelariKalcerRepository>();
    final method = await showPaymentSheet(
      context,
      title: 'Beli foto',
      total: p.price,
    );
    if (method == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await repo.buyPhotos(
        userEmail: widget.user.email,
        photos: [p],
        paymentMethod: method,
      );
      if (!mounted) return;
      setState(() {
        _purchased = true;
        _busy = false;
      });
      showSnack(context, 'Foto berhasil dibeli. Watermark sudah dihapus.');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorMessage(e), error: true);
      }
    }
  }

  Future<void> _report() async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Privasi & laporan'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Kami menghormati privasi pelari. Permintaan sembunyikan akan langsung menghapus foto dari pencarian.',
                ),
                style: TextStyle(color: AppColors.mutedOf(ctx), height: 1.4),
              ),
              const SizedBox(height: 8),
              for (final r in PhotoReportReasons.all)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(ctx.tr(r)),
                  onTap: () => Navigator.pop(ctx, r),
                ),
            ],
          ),
        ),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await context.read<PelariKalcerRepository>().reportPhoto(
        userEmail: widget.user.email,
        photoId: widget.photo.id,
        reason: reason,
      );
      if (!mounted) return;
      showSnack(context, 'Terima kasih, laporanmu sudah kami terima.');
      if (reason == PhotoReportReasons.hideMe) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.photo;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Foto')),
        actions: [
          IconButton(
            tooltip: context.tr('Privasi & laporan'),
            icon: const Icon(Icons.flag_outlined),
            onPressed: _report,
          ),
        ],
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 3 / 2,
            child: Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(child: NetImage(p.imageUrl)),
                if (!_purchased)
                  const Positioned.fill(child: WatermarkOverlay()),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.eventName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    InfoChip(Icons.place_outlined, p.spot),
                    InfoChip(
                      Icons.schedule,
                      '${context.shortDate(p.takenAt)} ${jam(p.takenAt)}',
                    ),
                    InfoChip(Icons.photo_camera_outlined, p.photographerName),
                    for (final b in p.bibs) InfoChip(Icons.tag, 'BIB $b'),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.innerSurfaceOf(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.lineOf(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.privacy_tip_outlined,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.tr('Privasi foto'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr(
                          'Jika Anda ada di foto ini dan tidak ingin dipublikasikan, sembunyikan foto dari pencarian pelari.',
                        ),
                        style: TextStyle(
                          color: AppColors.mutedOf(context),
                          height: 1.4,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _hidePhoto,
                          icon: const Icon(Icons.visibility_off_outlined),
                          label: Text(context.tr('Sembunyikan foto saya')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_purchased)
                  Row(
                    children: [
                      Icon(Icons.check_circle, color: AppColors.success),
                      SizedBox(width: 8),
                      Text(
                        context.tr('Foto ini sudah kamu miliki'),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  )
                else
                  PrimaryButton(
                    label: context.tr('Beli foto • {amount}', {
                      'amount': context.money(p.price),
                    }),
                    loading: _busy,
                    onPressed: _buy,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
