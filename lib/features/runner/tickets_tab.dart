import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import 'runner_cubits.dart';
import 'ticket_screen.dart';

class TicketsTab extends StatelessWidget {
  final SessionUser user;
  const TicketsTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TicketsCubit>();
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              context.tr('Tiket saya'),
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
          ),
          Expanded(
            child: BlocBuilder<TicketsCubit, Load<List<Registration>>>(
              builder: (context, s) => loadView<List<Registration>>(
                s,
                onRetry: cubit.load,
                isEmpty: (d) => d.isEmpty,
                emptyText:
                    'Belum ada tiket.\nDaftar event pertamamu di tab Event.',
                emptyIcon: Icons.confirmation_number_outlined,
                builder: (list) => RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final r = list[i];
                      return GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TicketScreen(registration: r),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.lineOf(context),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 70,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: .1,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      'BIB',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.mutedOf(context),
                                      ),
                                    ),
                                    Text(
                                      r.bib,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 20,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.eventName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${r.categoryName} • ${context.shortDate(r.eventDate)}',
                                      style: TextStyle(
                                        color: AppColors.mutedOf(context),
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.qr_code_2,
                                color: AppColors.mutedOf(context),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
