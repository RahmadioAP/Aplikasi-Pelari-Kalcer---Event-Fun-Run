import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/widgets/interactive_nav_bar.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import '../profile/profile_tab.dart';
import 'camera_screen.dart';
import 'dashboard_tab.dart';
import 'photographer_cubit.dart';
import 'upload_tab.dart';

class PhotographerShell extends StatefulWidget {
  final SessionUser user;
  const PhotographerShell({super.key, required this.user});

  @override
  State<PhotographerShell> createState() => _PhotographerShellState();
}

class _PhotographerShellState extends State<PhotographerShell> {
  // Nav index: 0=Dashboard, 1=Kamera (fullscreen push), 2=Upload, 3=Profile
  // IndexedStack index: 0=Dashboard, 1=Upload, 2=Profile
  int _navIndex = 0;
  int _stackIndex = 0;

  // Foto dari kamera yang menunggu untuk diunggah
  List<File> _pendingCameraFiles = [];
  late SessionUser _user;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
  }

  void _onProfileUpdated(SessionUser user) {
    setState(() => _user = user);
  }

  Future<void> _onNavTap(int i) async {
    if (i == 1) {
      // Buka layar kamera sebagai fullscreen dialog
      final result = await Navigator.push<List<File>>(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const CameraScreen(),
        ),
      );
      if (result != null && result.isNotEmpty && mounted) {
        // Setelah selesai memotret → langsung pindah ke tab Upload
        setState(() {
          _pendingCameraFiles = result;
          _navIndex = 2;
          _stackIndex = 1;
        });
      }
    } else {
      // 0 → stack 0, 2 → stack 1, 3 → stack 2
      final stackMap = <int, int>{0: 0, 2: 1, 3: 2};
      setState(() {
        _navIndex = i;
        _stackIndex = stackMap[i] ?? 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<PelariKalcerRepository>();
    return BlocProvider(
      create: (_) => PhotographerCubit(repo, _user.email)..load(),
      child: Scaffold(
        body: IndexedStack(
          index: _stackIndex,
          children: [
            DashboardTab(user: _user),
            UploadTab(
              user: _user,
              pendingCameraFiles: _pendingCameraFiles,
              onCameraFilesConsumed: () =>
                  setState(() => _pendingCameraFiles = []),
              onUploaded: () => setState(() {
                _navIndex = 0;
                _stackIndex = 0;
              }),
            ),
            ProfileTab(user: _user, onProfileUpdated: _onProfileUpdated),
          ],
        ),
        bottomNavigationBar: InteractiveNavBar(
          currentIndex: _navIndex,
          onTap: _onNavTap,
          items: const [
            InteractiveNavItem(
              icon: Icons.dashboard_outlined,
              activeIcon: Icons.dashboard_rounded,
              label: 'Dashboard',
            ),
            InteractiveNavItem(
              icon: Icons.camera_alt_outlined,
              activeIcon: Icons.camera_alt_rounded,
              label: 'Kamera',
            ),
            InteractiveNavItem(
              icon: Icons.cloud_upload_outlined,
              activeIcon: Icons.cloud_upload_rounded,
              label: 'Upload',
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
