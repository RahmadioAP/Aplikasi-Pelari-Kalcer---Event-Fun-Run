import 'package:dio/dio.dart';

import '../model/models.dart';
import 'pelari_kalcer_repository.dart';

/// Implementasi REST API. Endpoint & format JSON: docs/API.md
///
/// CATATAN: identitas user dikirim lewat header `X-User-Email` agar struktur
/// mudah dipahami. Untuk produksi, ganti dengan token (JWT) pada
/// ApiClient.create(token: ...) dan hapus header ini.
class RemotePelariKalcerRepository implements PelariKalcerRepository {
  final Dio _dio;
  RemotePelariKalcerRepository(this._dio);

  @override
  Future<RunEvent> createEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  }) async {
    final r = await _dio.post(
      '/events',
      data: _eventBody(event, organizerName),
      options: _as(organizerEmail),
    );
    return RunEvent.fromJson(_obj(r.data));
  }

  @override
  Future<RunEvent> updateEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  }) async {
    final r = await _dio.put(
      '/events/${Uri.encodeComponent(event.id)}',
      data: _eventBody(event, organizerName, includeCategoryIds: true),
      options: _as(organizerEmail),
    );
    return RunEvent.fromJson(_obj(r.data));
  }

  @override
  Future<void> deleteEvent({
    required String organizerEmail,
    required String organizerName,
    required String eventId,
  }) async {
    await _dio.delete(
      '/events/${Uri.encodeComponent(eventId)}',
      options: _as(organizerEmail),
    );
  }

  Map<String, dynamic> _eventBody(
    RunEvent event,
    String organizerName, {
    bool includeCategoryIds = false,
  }) => {
    'name': event.name,
    'description': event.description,
    'imageUrl': event.imageUrl,
    'date': event.date.toIso8601String(),
    'city': event.city,
    'venue': event.venue,
    'organizer': organizerName,
    'routeInfo': event.routeInfo,
    'facilities': event.facilities,
    'photoSpots': event.photoSpots,
    'categories': event.categories
        .map(
          (category) => {
            if (includeCategoryIds && category.id.isNotEmpty) 'id': category.id,
            'name': category.name,
            'distanceKm': category.distanceKm,
            'price': category.price,
            'quota': category.quota,
          },
        )
        .toList(),
  };

  Options _as(String email) => Options(headers: {'X-User-Email': email});

  List<Map<String, dynamic>> _list(dynamic data) {
    final raw = data is Map
        ? (data['data'] as List? ?? const [])
        : (data as List);
    return raw.cast<Map<String, dynamic>>();
  }

  Map<String, dynamic> _obj(dynamic data) {
    final m = data as Map<String, dynamic>;
    return (m['data'] is Map<String, dynamic>)
        ? m['data'] as Map<String, dynamic>
        : m;
  }

  @override
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm}) async {
    final r = await _dio.get(
      '/events',
      queryParameters: {
        if (query.isNotEmpty) 'q': query,
        if (distanceKm != null) 'distance': distanceKm,
      },
    );
    return _list(r.data).map(RunEvent.fromJson).toList();
  }

  @override
  Future<List<RunEvent>> getOrganizerEvents({
    required String organizerEmail,
    required String organizerName,
  }) async {
    final r = await _dio.get(
      '/events/organizer/me',
      options: _as(organizerEmail),
    );
    return _list(r.data).map(RunEvent.fromJson).toList();
  }

  @override
  Future<Registration> registerForEvent({
    required String userEmail,
    required String userName,
    required RunEvent event,
    required RaceCategory category,
    required String jerseySize,
    required String paymentMethod,
  }) async {
    final r = await _dio.post(
      '/registrations',
      data: {
        'eventId': event.id,
        'categoryId': category.id,
        'registrationPrice': event.registrationPrice,
        'runnerName': userName,
        'jerseySize': jerseySize,
        'paymentMethod': paymentMethod,
      },
      options: _as(userEmail),
    );
    return Registration.fromJson(_obj(r.data));
  }

  @override
  Future<List<Registration>> getMyRegistrations(String userEmail) async {
    final r = await _dio.get('/registrations/me', options: _as(userEmail));
    return _list(r.data).map(Registration.fromJson).toList();
  }

  @override
  Future<List<EventPhoto>> searchPhotos({
    required String userEmail,
    required String eventId,
    String bib = '',
    String spot = '',
  }) async {
    final r = await _dio.get(
      '/photos',
      queryParameters: {
        'eventId': eventId,
        if (bib.isNotEmpty) 'bib': bib,
        if (spot.isNotEmpty) 'spot': spot,
      },
      options: _as(userEmail),
    );
    return _list(r.data)
        .map(EventPhoto.fromJson)
        .where((photo) => photo.available && !photo.hidden)
        .toList();
  }

  @override
  Future<PhotoOrder> buyPhotos({
    required String userEmail,
    required List<EventPhoto> photos,
    required String paymentMethod,
  }) async {
    final r = await _dio.post(
      '/orders',
      data: {
        'photoIds': photos.map((p) => p.id).toList(),
        'paymentMethod': paymentMethod,
      },
      options: _as(userEmail),
    );
    return PhotoOrder.fromJson(_obj(r.data));
  }

  @override
  Future<List<EventPhoto>> getPurchasedPhotos(String userEmail) async {
    final r = await _dio.get('/orders/me/photos', options: _as(userEmail));
    return _list(r.data).map(EventPhoto.fromJson).toList();
  }

  @override
  Future<void> reportPhoto({
    required String userEmail,
    required String photoId,
    required String reason,
  }) async {
    await _dio.post(
      '/photos/$photoId/report',
      data: {'reason': reason},
      options: _as(userEmail),
    );
  }

  @override
  Future<EventPhoto> uploadPhoto({
    required String photographerEmail,
    required String photographerName,
    required RunEvent event,
    required String filePath,
    required String spot,
    required List<String> bibs,
    required int price,
  }) async {
    final form = FormData.fromMap({
      'eventId': event.id,
      'spot': spot,
      'bibs': bibs.join(','),
      'price': price,
      'photographerName': photographerName,
      'file': await MultipartFile.fromFile(filePath),
    });
    final r = await _dio.post(
      '/photos',
      data: form,
      options: _as(photographerEmail),
    );
    return EventPhoto.fromJson(_obj(r.data));
  }

  @override
  Future<List<EventPhoto>> getPhotographerPhotos(String email) async {
    final r = await _dio.get('/photographers/me/photos', options: _as(email));
    return _list(
      r.data,
    ).map(EventPhoto.fromJson).where((photo) => photo.available).toList();
  }

  @override
  Future<PhotographerStats> getPhotographerStats(String email) async {
    final r = await _dio.get('/photographers/me/stats', options: _as(email));
    return PhotographerStats.fromJson(_obj(r.data));
  }
}
