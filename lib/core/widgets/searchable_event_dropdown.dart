import 'package:flutter/material.dart';

import '../../data/model/models.dart';
import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';

class SearchableEventDropdown extends StatelessWidget {
  final List<RunEvent> events;
  final RunEvent? selectedEvent;
  final ValueChanged<RunEvent?> onSelected;

  const SearchableEventDropdown({
    super.key,
    required this.events,
    required this.selectedEvent,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final background = isDark ? AppColors.darkSurface : AppColors.paper;
    final fieldBackground = AppColors.surfaceOf(context);
    final foreground = AppColors.inkOf(context);
    final border = AppColors.lineOf(context);
    final menuHeight = (MediaQuery.sizeOf(context).height * 0.52)
        .clamp(220.0, 420.0)
        .toDouble();

    return DropdownMenu<RunEvent>(
      key: ValueKey(selectedEvent?.id),
      initialSelection: selectedEvent,
      expandedInsets: EdgeInsets.zero,
      menuHeight: menuHeight,
      enableFilter: true,
      requestFocusOnTap: true,
      label: Text(context.tr('Cari dan pilih event')),
      leadingIcon: const Icon(Icons.search),
      textStyle: TextStyle(color: foreground, fontWeight: FontWeight.w600),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldBackground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(background),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: isDark ? 0.3 : 0.12),
        ),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: border),
          ),
        ),
      ),
      dropdownMenuEntries: [
        for (final event in events)
          DropdownMenuEntry(
            value: event,
            label: '${event.name} • ${event.city}',
            leadingIcon: Icon(
              Icons.event_outlined,
              color: AppColors.primary.withValues(alpha: 0.9),
            ),
            labelWidget: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${event.city} • ${event.venue}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.mutedOf(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            style: ButtonStyle(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.focused) ||
                    states.contains(WidgetState.selected)) {
                  return AppColors.primary.withValues(alpha: 0.1);
                }
                if (states.contains(WidgetState.hovered)) {
                  return AppColors.primary.withValues(alpha: 0.05);
                }
                return Colors.transparent;
              }),
            ),
          ),
      ],
      onSelected: onSelected,
    );
  }
}
