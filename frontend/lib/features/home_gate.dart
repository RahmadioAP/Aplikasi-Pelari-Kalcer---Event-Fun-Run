import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/model/user_model.dart';
import '../data/repo/auth_repository.dart';
import 'app_routes.dart';
import 'photographer/photographer_shell.dart';
import 'organizer/organizer_shell.dart';
import 'runner/runner_shell.dart';

/// Memuat pengguna dari sesi lalu menampilkan shell sesuai peran.
class HomeGate extends StatelessWidget {
  const HomeGate({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SessionUser?>(
      future: context.read<SessionRepository>().currentUser(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snap.data;
        if (user == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacementNamed(context, AppRoutes.signIn);
          });
          return const Scaffold(body: SizedBox.shrink());
        }
        if (user.isOrganizer) return OrganizerShell(user: user);
        return user.isPhotographer
            ? PhotographerShell(user: user)
            : RunnerShell(user: user);
      },
    );
  }
}
