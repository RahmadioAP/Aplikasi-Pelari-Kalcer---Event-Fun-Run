import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import 'ticket_screen.dart';

class RegisterScreen extends StatefulWidget {
  final RunEvent event;
  final SessionUser user;
  final VoidCallback onRegistered;
  const RegisterScreen({
    super.key,
    required this.event,
    required this.user,
    required this.onRegistered,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  String _size = 'M';
  bool _busy = false;

  static const _sizes = ['S', 'M', 'L', 'XL', 'XXL'];

  Future<void> _checkout() async {
    final cat = widget.event.registrationCategory;
    if (cat == null || cat.soldOut) return;
    final repo = context.read<PelariKalcerRepository>();
    final method = await showPaymentSheet(
      context,
      title: '${widget.event.name} - ${cat.name}',
      total: widget.event.registrationPrice,
    );
    if (method == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final reg = await repo.registerForEvent(
        userEmail: widget.user.email,
        userName: widget.user.name,
        event: widget.event,
        category: cat,
        jerseySize: _size,
        paymentMethod: method,
      );
      widget.onRegistered();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TicketScreen(registration: reg, justPaid: true),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorMessage(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final category = e.registrationCategory;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Pendaftaran'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          Text(
            e.name,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          Text(
            '${context.fullDate(e.date)} • ${e.venue}',
            style: TextStyle(color: AppColors.mutedOf(context)),
          ),
          SectionTitle(context.tr('Kategori & Harga')),
          if (category == null)
            Text(context.tr('Tidak ada kategori tersedia.'))
          else
            Opacity(
              opacity: category.soldOut ? .5 : 1,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.lineOf(context)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      color: category.soldOut
                          ? AppColors.mutedOf(context)
                          : AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            category.soldOut
                                ? context.tr('Kuota penuh')
                                : context.tr('Sisa {count} slot', {
                                    'count': category.remaining,
                                  }),
                            style: TextStyle(
                              color: AppColors.mutedOf(context),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      context.money(e.registrationPrice),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
          SectionTitle(context.tr('Ukuran jersey')),
          Wrap(
            spacing: 8,
            children: [
              for (final s in _sizes)
                ChoiceChip(
                  label: Text(s),
                  selected: _size == s,
                  showCheckmark: false,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: _size == s ? Colors.white : AppColors.inkOf(context),
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => setState(() => _size = s),
                ),
            ],
          ),
          SectionTitle(context.tr('Data peserta')),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lineOf(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.user.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  widget.user.email,
                  style: TextStyle(color: AppColors.mutedOf(context)),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: PrimaryButton(
            label: category == null
                ? context.tr('Tidak ada kategori tersedia.')
                : category.soldOut
                ? context.tr('Kuota penuh')
                : context.tr('Bayar {amount}', {
                    'amount': context.money(e.registrationPrice),
                  }),
            loading: _busy,
            onPressed: category == null || category.soldOut ? null : _checkout,
          ),
        ),
      ),
    );
  }
}
