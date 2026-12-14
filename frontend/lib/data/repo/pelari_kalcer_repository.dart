import '../model/models.dart';

/// Kontrak data aplikasi. Ada dua implementasi:
///  - MockPelariKalcerRepository   : data dummy di memori (opsional, tanpa server)
///  - RemotePelariKalcerRepository : memanggil REST API (lihat docs/API.md)
abstract class PelariKalcerRepository {
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm});

  Future<List<RunEvent>> getOrganizerEvents({
    required String organizerEmail,
    required String organizerName,
  });

  Future<RunEvent> createEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  });

  Future<RunEvent> updateEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  });

  Future<void> deleteEvent({
    required String organizerEmail,
    required String organizerName,
    required String eventId,
  });

  Future<Registration> registerForEvent({
    required String userEmail,
    required String userName,
    required RunEvent event,
    required RaceCategory category,
    required String jerseySize,
    required String paymentMethod,
  });

  Future<List<Registration>> getMyRegistrations(String userEmail);

  Future<List<EventPhoto>> searchPhotos({
    required String userEmail,
    required String eventId,
    String bib = '',
    String spot = '',
  });

  Future<PhotoOrder> buyPhotos({
    required String userEmail,
    required List<EventPhoto> photos,
    required String paymentMethod,
  });

  Future<List<EventPhoto>> getPurchasedPhotos(String userEmail);

  Future<void> reportPhoto({
    required String userEmail,
    required String photoId,
    required String reason,
  });

  Future<EventPhoto> uploadPhoto({
    required String photographerEmail,
    required String photographerName,
    required RunEvent event,
    required String filePath,
    required String spot,
    required List<String> bibs,
    required int price,
  });

  Future<List<EventPhoto>> getPhotographerPhotos(String email);

  Future<PhotographerStats> getPhotographerStats(String email);
}
