import '../../core/load_cubit.dart';
import '../../data/model/models.dart';
import '../../data/repo/pelari_kalcer_repository.dart';

class PhotographerDashboard {
  final PhotographerStats stats;
  final List<EventPhoto> photos;
  const PhotographerDashboard(this.stats, this.photos);
}

class PhotographerCubit extends LoadCubit<PhotographerDashboard> {
  final PelariKalcerRepository repo;
  final String email;
  PhotographerCubit(this.repo, this.email);

  @override
  Future<PhotographerDashboard> fetch() async {
    final stats = await repo.getPhotographerStats(email);
    final photos = await repo.getPhotographerPhotos(email);
    return PhotographerDashboard(stats, photos);
  }
}
