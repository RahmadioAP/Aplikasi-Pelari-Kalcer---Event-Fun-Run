import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../core/widgets/widgets.dart';
import '../../data/model/models.dart';
import '../../data/model/user_model.dart';
import '../../data/repo/pelari_kalcer_repository.dart';
import 'photo_detail_screen.dart';
import 'runner_cubits.dart';

class MyPhotosScreen extends StatelessWidget {
  final SessionUser user;
  const MyPhotosScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (c) =>
          MyPhotosCubit(c.read<PelariKalcerRepository>(), user.email)..load(),
      child: Scaffold(
        appBar: AppBar(title: Text(context.tr('Foto saya'))),
        body: BlocBuilder<MyPhotosCubit, Load<List<EventPhoto>>>(
          builder: (context, s) => loadView<List<EventPhoto>>(
            s,
            onRetry: context.read<MyPhotosCubit>().load,
            isEmpty: (d) => d.isEmpty,
            emptyText: context.tr(
              'Kamu belum membeli foto.\nCari fotomu di tab Foto.',
            ),
            emptyIcon: Icons.collections_outlined,
            builder: (photos) => GridView.builder(
              padding: const EdgeInsets.all(20),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: photos.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        PhotoDetailScreen(photo: photos[i], user: user),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: NetImage(photos[i].imageUrl),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
