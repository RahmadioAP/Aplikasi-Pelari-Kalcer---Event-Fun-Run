import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/interactive_nav_bar.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import '../profile/profile_tab.dart';
import 'events_tab.dart';
import 'photos_tab.dart';
import 'run_tracker_tab.dart';
import 'runner_cubits.dart';
import 'tickets_tab.dart';

class RunnerShell extends StatefulWidget {
  final SessionUser user;
  const RunnerShell({super.key, required this.user});

  @override
  State<RunnerShell> createState() => _RunnerShellState();
}

class _RunnerShellState extends State<RunnerShell> {
  int _index = 0;
  late SessionUser _user;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
  }

  void _onProfileUpdated(SessionUser user) {
    setState(() => _user = user);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<PelariKalcerRepository>();
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => EventsCubit(repo)..load()),
        BlocProvider(create: (_) => TicketsCubit(repo, _user.email)..load()),
      ],
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [
            EventsTab(user: _user),
            PhotosTab(user: _user),
            RunTrackerTab(active: _index == 2),
            TicketsTab(user: _user),
            ProfileTab(user: _user, onProfileUpdated: _onProfileUpdated),
          ],
        ),
        bottomNavigationBar: InteractiveNavBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
          items: const [
            InteractiveNavItem(
              icon: Icons.event_outlined,
              activeIcon: Icons.event_rounded,
              label: 'Events',
            ),
            InteractiveNavItem(
              icon: Icons.photo_library_outlined,
              activeIcon: Icons.photo_library_rounded,
              label: 'Photos',
            ),
            InteractiveNavItem(
              icon: Icons.directions_run_outlined,
              activeIcon: Icons.directions_run_rounded,
              label: 'Lari',
            ),
            InteractiveNavItem(
              icon: Icons.confirmation_number_outlined,
              activeIcon: Icons.confirmation_number_rounded,
              label: 'Tickets',
            ),
            InteractiveNavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
