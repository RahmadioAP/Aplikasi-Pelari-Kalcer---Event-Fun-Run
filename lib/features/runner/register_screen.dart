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
  RaceCategory? _category;
  String _size = 'M';
  bool _busy = false;

  static const _sizes = ['S', 'M', 'L', 'XL', 'XXL'];

  Future<void> _checkout() async {
    final cat = _category;
    if (cat == null) return;
    final repo = context.read<PelariKalcerRepository>();
    final method = await showPaymentSheet(
      context,
      title: '${widget.event.name} - ${cat.name}',
      total: cat.price,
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
          SectionTitle(context.tr('Pilih kategori')),
          for (final c in e.categories)
            GestureDetector(
              onTap: c.soldOut ? null : () => setState(() => _category = c),
              child: Opacity(
                opacity: c.soldOut ? .5 : 1,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _category == c
                          ? AppColors.primary
                          : AppColors.lineOf(context),
                      width: _category == c ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _category == c
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: _category == c
                            ? AppColors.primary
                            : AppColors.mutedOf(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              c.soldOut
                                  ? context.tr('Kuota penuh')
                                  : context.tr('Sisa {count} slot', {
                                      'count': c.remaining,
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
                        context.money(c.price),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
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
            label: _category == null
                ? context.tr('Pilih kategori dulu')
                : context.tr('Bayar {amount}', {
                    'amount': context.money(_category!.price),
                  }),
            loading: _busy,
            onPressed: _category == null ? null : _checkout,
          ),
        ),
      ),
    );
  }
}
