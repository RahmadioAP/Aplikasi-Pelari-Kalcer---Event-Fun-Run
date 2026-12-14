import 'dart:io';

import 'package:flutter/material.dart';

import '../app_config.dart';
import '../load_cubit.dart';
import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';

export '../localization/app_localizations.dart';

class PelariKalcerLogo extends StatelessWidget {
  final double size;
  final bool light;
  const PelariKalcerLogo({super.key, this.size = 36, this.light = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: light ? Colors.white : AppColors.primary,
            borderRadius: BorderRadius.circular(size * .3),
          ),
          child: Icon(
            Icons.directions_run_rounded,
            color: light ? AppColors.primary : Colors.white,
            size: size * .65,
          ),
        ),
        SizedBox(width: size * .3),
        Text(
          'Pelari Kalcer',
          style: TextStyle(
            fontSize: size * .75,
            fontWeight: FontWeight.w900,
            letterSpacing: -.5,
            color: light ? Colors.white : AppColors.inkOf(context),
          ),
        ),
      ],
    );
  }
}

/// Menampilkan gambar dari URL, aset aplikasi, atau path file lokal.
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  const NetImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: AppColors.innerSurfaceOf(context),
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: AppColors.mutedOf(context)),
    );
    if (url.startsWith('assets/')) {
      return Image.asset(
        url,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    if (!url.startsWith('http')) {
      return Image.file(
        File(url),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    return Image.network(
      url,
      fit: fit,
      width: width,
      height: height,
      loadingBuilder: (c, child, p) => p == null ? child : placeholder,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// Watermark "PELARI KALCER" berulang untuk foto yang belum dibeli.
/// Pakai di dalam Stack: Positioned.fill(child: WatermarkOverlay()).
class WatermarkOverlay extends StatelessWidget {
  const WatermarkOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: Colors.white.withValues(alpha: .5),
      fontWeight: FontWeight.w800,
      letterSpacing: 2,
      fontSize: 14,
      shadows: const [Shadow(blurRadius: 2, color: Colors.black38)],
    );
    return IgnorePointer(
      child: ClipRect(
        child: OverflowBox(
          maxWidth: double.infinity,
          maxHeight: double.infinity,
          child: Transform.rotate(
            angle: -0.5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                10,
                (r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      7,
                      (i) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('PELARI KALCER', style: style),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final double borderRadius;
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: .4),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(context.tr(label)),
                ],
              ),
      ),
    );
  }
}

InputDecoration fieldDecoration(
  String label, {
  IconData? icon,
  String? hint,
  Widget? suffix,
}) {
  return InputDecoration(
    labelText: translateAppString(
      label,
      AppLocaleController.instance.value.languageCode,
    ),
    hintText: hint == null
        ? null
        : translateAppString(
            hint,
            AppLocaleController.instance.value.languageCode,
          ),
    prefixIcon: icon == null ? null : Icon(icon),
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
  );
}

class InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoChip(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            context.tr(text),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.inkOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      context.tr(text),
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: AppColors.inkOf(context),
      ),
    ),
  );
}

class MessageView extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const MessageView({
    super.key,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.mutedOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: muted.withValues(alpha: .6)),
            const SizedBox(height: 12),
            Text(
              context.tr(text),
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, height: 1.4),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onAction,
                child: Text(context.tr(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Helper untuk menampilkan state Load<T> (loading, error, kosong, data).
Widget loadView<T>(
  Load<T> s, {
  required Widget Function(T data) builder,
  required VoidCallback onRetry,
  bool Function(T data)? isEmpty,
  String emptyText = 'Belum ada data.',
  IconData emptyIcon = Icons.inbox_outlined,
}) {
  if (s.loading && s.data == null) {
    return const Center(child: CircularProgressIndicator());
  }
  if (s.error != null && s.data == null) {
    return MessageView(
      icon: Icons.wifi_off_rounded,
      text: s.error!,
      actionLabel: 'Coba lagi',
      onAction: onRetry,
    );
  }
  final d = s.data;
  if (d == null) return const SizedBox.shrink();
  if (isEmpty != null && isEmpty(d))
    return MessageView(icon: emptyIcon, text: emptyText);
  return builder(d);
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final dark = AppColors.isDark(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          context.tr(message),
          style: TextStyle(color: dark ? AppColors.darkText : Colors.white),
        ),
        backgroundColor: error
            ? AppColors.danger
            : (dark ? AppColors.darkInner : AppColors.ink),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Simulasi checkout. Mengembalikan nama metode bila "berhasil", null bila dibatalkan.
Future<String?> showPaymentSheet(
  BuildContext context, {
  required String title,
  required int total,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _PaymentSheet(title: title, total: total),
  );
}

class _PaymentSheet extends StatefulWidget {
  final String title;
  final int total;
  const _PaymentSheet({required this.title, required this.total});

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  String _method = AppConfig.paymentMethods.first;
  bool _paying = false;

  Future<void> _pay() async {
    setState(() => _paying = true);
    await Future.delayed(const Duration(milliseconds: 1400));
    if (mounted) Navigator.pop(context, _method);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.lineOf(context),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr(widget.title),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            context.money(widget.total),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(
                alpha: AppColors.isDark(context) ? 0.14 : 0.08,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr(
                      'Mode simulasi: tidak ada uang sungguhan yang dipotong.',
                    ),
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final m in AppConfig.paymentMethods)
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: !_paying,
              leading: Icon(
                _method == m
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: _method == m
                    ? AppColors.primary
                    : AppColors.mutedOf(context),
              ),
              title: Text(
                context.tr(m),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => setState(() => _method = m),
            ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: context.tr('Bayar {amount}', {
              'amount': context.money(widget.total),
            }),
            loading: _paying,
            onPressed: _pay,
          ),
        ],
      ),
    );
  }
}
