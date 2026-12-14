import '../../core/load_cubit.dart';
import '../../data/model/models.dart';
import '../../data/repo/pelari_kalcer_repository.dart';

class EventsCubit extends LoadCubit<List<RunEvent>> {
  final PelariKalcerRepository repo;
  String query = '';
  int? distance;
  EventsCubit(this.repo);

  @override
  Future<List<RunEvent>> fetch() => repo.getEvents(query: query, distanceKm: distance);

  void setQuery(String q) {
    query = q;
    load();
  }

  void setDistance(int? d) {
    distance = d;
    load();
  }
}

class TicketsCubit extends LoadCubit<List<Registration>> {
  final PelariKalcerRepository repo;
  final String email;
  TicketsCubit(this.repo, this.email);

  @override
  Future<List<Registration>> fetch() => repo.getMyRegistrations(email);
}

/// Pencarian foto. State awal = belum mencari (data null, tidak loading).
class PhotoSearchCubit extends LoadCubit<List<EventPhoto>> {
  final PelariKalcerRepository repo;
  final String email;
  String? eventId;
  String bib = '';
  String spot = '';

  PhotoSearchCubit(this.repo, this.email) : super(const Load<List<EventPhoto>>());

  bool get hasSearched => eventId != null;

  @override
  Future<List<EventPhoto>> fetch() {
    return repo.searchPhotos(userEmail: email, eventId: eventId!, bib: bib, spot: spot);
  }

  Future<void> search({required String event, String bibNumber = '', String spotName = ''}) {
    eventId = event;
    bib = bibNumber;
    spot = spotName;
    return load();
  }
}

class MyPhotosCubit extends LoadCubit<List<EventPhoto>> {
  final PelariKalcerRepository repo;
  final String email;
  MyPhotosCubit(this.repo, this.email);

  @override
  Future<List<EventPhoto>> fetch() => repo.getPurchasedPhotos(email);
}
