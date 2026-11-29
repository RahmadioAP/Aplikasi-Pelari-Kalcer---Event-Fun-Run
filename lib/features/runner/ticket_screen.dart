import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/model/models.dart';

class TicketScreen extends StatelessWidget {
  final Registration registration;
  final bool justPaid;
  const TicketScreen({
    super.key,
    required this.registration,
    this.justPaid = false,
  });

  Widget _kv(BuildContext context, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(context.tr(k), style: const TextStyle(color: AppColors.muted)),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = registration;
    return Scaffold(
      backgroundColor: AppColors.ink,
      appBar: AppBar(
        title: Text(context.tr('Tiket')),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (justPaid)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr(
                        'Pembayaran berhasil! Sampai jumpa di garis start.',
                      ),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(
                  r.eventName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${context.fullDate(r.eventDate)} • ${jam(r.eventDate)} WIB',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                Text(
                  context.tr('NOMOR BIB'),
                  style: TextStyle(
                    letterSpacing: 2,
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  r.bib,
                  style: const TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                    height: 1.1,
                  ),
                ),
                Text(
                  r.categoryName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 18),
                QrImageView(
                  data: r.code,
                  size: 190,
                  backgroundColor: Colors.white,
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('Tunjukkan QR ini saat pengambilan race pack'),
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const Divider(height: 32),
                _kv(context, 'Peserta', r.runnerName),
                _kv(context, 'Lokasi', '${r.venue}, ${r.city}'),
                _kv(context, 'Jersey', r.jerseySize),
                _kv(
                  context,
                  'Pembayaran',
                  '${context.tr(r.paymentMethod)} • ${context.money(r.amount)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr(
              'Simpan nomor BIB-mu. Setelah event, pakai nomor ini untuk mencari fotomu di menu Foto.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.4),
          ),
        ],
      ),
    );
  }
}
