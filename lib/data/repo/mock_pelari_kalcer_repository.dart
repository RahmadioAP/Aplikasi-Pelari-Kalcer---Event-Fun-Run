import '../../core/app_config.dart';
import '../model/models.dart';
import 'pelari_kalcer_repository.dart';

/// Implementasi dummy: semua data disimpan di memori (hilang saat aplikasi
/// ditutup). Dipakai agar aplikasi bisa dicoba tanpa backend.
class MockPelariKalcerRepository implements PelariKalcerRepository {
  final List<RunEvent> _events = _seedEvents();
  final Map<String, String> _eventOwnerEmails = {};
  late final List<EventPhoto> _photos = _seedPhotos(_events);
  final List<Registration> _regs = [];
  final Map<String, Set<String>> _owned = {}; // email -> id foto yang dibeli
  final List<PhotoOrder> _orders = [];
  int _bib = 2000;
  int _seq = 0;

  Future<void> _delay([int ms = 350]) =>
      Future.delayed(Duration(milliseconds: ms));
  String _id(String p) =>
      '$p-${++_seq}-${DateTime.now().millisecondsSinceEpoch}';

  @override
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm}) async {
    await _delay();
    final q = query.trim().toLowerCase();
    final list = _events.where((e) {
      final okQ =
          q.isEmpty ||
          e.name.toLowerCase().contains(q) ||
          e.city.toLowerCase().contains(q) ||
          e.venue.toLowerCase().contains(q);
      final okD =
          distanceKm == null ||
          e.categories.any((c) => c.distanceKm.round() == distanceKm);
      return okQ && okD;
    }).toList();
    // event mendatang dulu (terdekat), event lampau di bawah
    list.sort((a, b) {
      if (a.isPast != b.isPast) return a.isPast ? 1 : -1;
      return a.isPast ? b.date.compareTo(a.date) : a.date.compareTo(b.date);
    });
    return list;
  }

  @override
  Future<List<RunEvent>> getOrganizerEvents({
    required String organizerEmail,
    required String organizerName,
  }) async {
    final events = await getEvents();
    return events.where((event) {
      final ownerEmail = _eventOwnerEmails[event.id];
      return ownerEmail == organizerEmail ||
          (ownerEmail == null && event.organizer == organizerName);
    }).toList();
  }

  @override
  Future<RunEvent> createEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  }) async {
    await _delay();
    final created = RunEvent(
      id: _id('event'),
      name: event.name,
      description: event.description,
      imageUrl: event.imageUrl,
      date: event.date,
      city: event.city,
      venue: event.venue,
      organizer: organizerName,
      routeInfo: event.routeInfo,
      facilities: event.facilities,
      photoSpots: event.photoLocations,
      categories: event.categories,
    );
    _events.insert(0, created);
    _eventOwnerEmails[created.id] = organizerEmail;
    return created;
  }

  @override
  Future<RunEvent> updateEvent({
    required String organizerEmail,
    required String organizerName,
    required RunEvent event,
  }) async {
    await _delay();
    final eventIndex = _events.indexWhere((item) => item.id == event.id);
    final existingEvent = eventIndex == -1 ? null : _events[eventIndex];
    final ownerEmail = _eventOwnerEmails[event.id];
    if (existingEvent == null ||
        (ownerEmail != null
            ? ownerEmail != organizerEmail
            : existingEvent.organizer != organizerName)) {
      throw Exception('Event tidak ditemukan atau bukan milik Anda.');
    }

    final previous = existingEvent;
    final existingCategories = {
      for (final category in previous.categories) category.id: category,
    };
    final submittedCategoryIds = event.categories
        .map((category) => category.id)
        .toSet();
    for (final category in previous.categories) {
      if (category.registered > 0 &&
          !submittedCategoryIds.contains(category.id)) {
        throw Exception(
          'Kategori ${category.name} memiliki peserta terdaftar dan tidak dapat dihapus.',
        );
      }
    }
    final updatedCategories = event.categories.map((category) {
      final existing = existingCategories[category.id];
      if (existing != null && category.quota < existing.registered) {
        throw Exception(
          'Kuota kategori ${category.name} tidak boleh kurang dari jumlah peserta terdaftar.',
        );
      }
      return RaceCategory(
        id: category.id,
        name: category.name,
        distanceKm: category.distanceKm,
        price: category.price,
        quota: category.quota,
        registered: existing?.registered ?? category.registered,
      );
    }).toList();
    final updated = RunEvent(
      id: previous.id,
      name: event.name,
      description: event.description,
      imageUrl: event.imageUrl,
      date: event.date,
      city: event.city,
      venue: event.venue,
      organizer: organizerName,
      routeInfo: event.routeInfo,
      facilities: event.facilities,
      photoSpots: event.photoLocations,
      categories: updatedCategories,
    );
    _events[eventIndex] = updated;
    _eventOwnerEmails[event.id] = organizerEmail;

    for (var index = 0; index < _regs.length; index++) {
      final registration = _regs[index];
      if (registration.eventId != previous.id) continue;
      var updatedCategoryName = registration.categoryName;
      for (final oldCategory in previous.categories) {
        if (oldCategory.name != registration.categoryName) continue;
        final updatedCategory = updatedCategories
            .where((category) => category.id == oldCategory.id)
            .toList();
        if (updatedCategory.isNotEmpty) {
          updatedCategoryName = updatedCategory.first.name;
        }
        break;
      }
      _regs[index] = Registration(
        id: registration.id,
        eventId: registration.eventId,
        eventName: updated.name,
        eventDate: updated.date,
        venue: updated.venue,
        city: updated.city,
        categoryName: updatedCategoryName,
        bib: registration.bib,
        runnerName: registration.runnerName,
        runnerEmail: registration.runnerEmail,
        jerseySize: registration.jerseySize,
        amount: registration.amount,
        paymentMethod: registration.paymentMethod,
        code: registration.code,
        createdAt: registration.createdAt,
      );
    }
    return updated;
  }

  @override
  Future<void> deleteEvent({
    required String organizerEmail,
    required String organizerName,
    required String eventId,
  }) async {
    await _delay();
    final eventIndex = _events.indexWhere((event) => event.id == eventId);
    final existingEvent = eventIndex == -1 ? null : _events[eventIndex];
    final ownerEmail = _eventOwnerEmails[eventId];
    if (existingEvent == null ||
        (ownerEmail != null
            ? ownerEmail != organizerEmail
            : existingEvent.organizer != organizerName)) {
      throw Exception('Event tidak ditemukan atau bukan milik Anda.');
    }
    final hasRegistrations = _regs.any(
      (registration) => registration.eventId == eventId,
    );
    final hasPhotos = _photos.any((photo) => photo.eventId == eventId);
    if (hasRegistrations || hasPhotos) {
      throw Exception(
        'Event ini memiliki peserta atau foto terkait dan tidak dapat dihapus.',
      );
    }
    _events.removeAt(eventIndex);
    _eventOwnerEmails.remove(eventId);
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
    await _delay();
    if (event.isPast) throw Exception('Pendaftaran event ini sudah ditutup.');
    if (category.soldOut)
      throw Exception('Kuota kategori ${category.name} sudah penuh.');
    final dup = _regs.any(
      (r) => r.eventId == event.id && r.runnerEmail == userEmail,
    );
    if (dup) throw Exception('Kamu sudah terdaftar di event ini.');

    category.registered++;
    final bib = (++_bib).toString();
    final reg = Registration(
      id: _id('reg'),
      eventId: event.id,
      eventName: event.name,
      eventDate: event.date,
      venue: event.venue,
      city: event.city,
      categoryName: category.name,
      bib: bib,
      runnerName: userName,
      runnerEmail: userEmail,
      jerseySize: jerseySize,
      amount: event.registrationPrice,
      paymentMethod: paymentMethod,
      code: 'KALCER|${event.id}|$bib|$userEmail',
      createdAt: DateTime.now(),
    );
    _regs.insert(0, reg);
    return reg;
  }

  @override
  Future<List<Registration>> getMyRegistrations(String userEmail) async {
    await _delay(200);
    return _regs.where((r) => r.runnerEmail == userEmail).toList();
  }

  @override
  Future<List<EventPhoto>> searchPhotos({
    required String userEmail,
    required String eventId,
    String bib = '',
    String spot = '',
  }) async {
    await _delay();
    final owned = _owned[userEmail] ?? <String>{};
    final b = bib.trim();
    final res = _photos
        .where((p) {
          if (p.eventId != eventId || p.hidden || !p.available) return false;
          if (b.isNotEmpty && !p.bibs.contains(b)) return false;
          if (spot.isNotEmpty && p.spot != spot) return false;
          return true;
        })
        .map((p) => p.copyWith(purchased: owned.contains(p.id)))
        .toList();
    res.sort((a, b) => a.takenAt.compareTo(b.takenAt));
    return res;
  }

  @override
  Future<PhotoOrder> buyPhotos({
    required String userEmail,
    required List<EventPhoto> photos,
    required String paymentMethod,
  }) async {
    await _delay();
    final owned = _owned.putIfAbsent(userEmail, () => <String>{});
    var total = 0;
    var count = 0;
    for (final p in photos) {
      if (owned.contains(p.id)) continue;
      final i = _photos.indexWhere((x) => x.id == p.id);
      if (i < 0) continue;
      owned.add(p.id);
      _photos[i] = _photos[i].copyWith(
        soldCount: _photos[i].soldCount + 1,
        available: false,
      );
      total += _photos[i].price;
      count++;
    }
    final order = PhotoOrder(
      id: _id('ord'),
      total: total,
      photoCount: count,
      paymentMethod: paymentMethod,
      createdAt: DateTime.now(),
    );
    _orders.add(order);
    return order;
  }

  @override
  Future<List<EventPhoto>> getPurchasedPhotos(String userEmail) async {
    await _delay(200);
    final owned = _owned[userEmail] ?? <String>{};
    return _photos
        .where((p) => owned.contains(p.id))
        .map((p) => p.copyWith(purchased: true))
        .toList();
  }

  @override
  Future<void> reportPhoto({
    required String userEmail,
    required String photoId,
    required String reason,
  }) async {
    await _delay(250);
    // Permintaan "sembunyikan" langsung menyembunyikan foto dari pencarian.
    if (reason == PhotoReportReasons.hideMe) {
      final i = _photos.indexWhere((p) => p.id == photoId);
      if (i >= 0) _photos[i] = _photos[i].copyWith(hidden: true);
    }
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
    await _delay(400);
    final photo = EventPhoto(
      id: _id('photo'),
      eventId: event.id,
      eventName: event.name,
      spot: spot,
      photographerEmail: photographerEmail,
      photographerName: photographerName,
      imageUrl: filePath, // path file lokal pada mode dummy
      bibs: bibs,
      price: price,
      takenAt: DateTime.now(),
    );
    _photos.insert(0, photo);
    return photo;
  }

  @override
  Future<List<EventPhoto>> getPhotographerPhotos(String email) async {
    await _delay(200);
    return _photos
        .where((p) => p.photographerEmail == email && p.available)
        .toList();
  }

  @override
  Future<PhotographerStats> getPhotographerStats(String email) async {
    await _delay(200);
    final mine = _photos.where((p) => p.photographerEmail == email).toList();
    final sold = mine.fold<int>(0, (s, p) => s + p.soldCount);
    final gross = mine.fold<int>(0, (s, p) => s + p.soldCount * p.price);
    final net = gross * (100 - AppConfig.platformFeePercent) ~/ 100;
    return PhotographerStats(
      totalPhotos: mine.length,
      totalSold: sold,
      grossRevenue: gross,
      netRevenue: net,
    );
  }
}

// ------------------------------------------------------------------ seed data

// Sampul event: aset lokal unik diikuti foto lari unik dari Unsplash.
const _eventImages = <String, String>{
  'e1': 'assets/images/fun_run/fun_run_01.jpg',
  'e2': 'assets/images/fun_run/fun_run_02.jpg',
  'e3': 'assets/images/fun_run/fun_run_03.jpg',
  'e4': 'assets/images/fun_run/fun_run_04.jpg',
  'e5': 'assets/images/fun_run/fun_run_05.jpg',
  'e6': 'assets/images/fun_run/fun_run_06.jpg',
  'e7': 'assets/images/fun_run/fun_run_07.jpg',
  'e8': 'assets/images/fun_run/fun_run_08.jpg',
  'e9': 'assets/images/fun_run/fun_run_09.jpg',
  'e10': 'assets/images/fun_run/fun_run_10.jpg',
  'e11': 'assets/images/fun_run/fun_run_11.jpg',
  'e12': 'assets/images/fun_run/fun_run_12.jpg',
  'e13': 'assets/images/fun_run/fun_run_13.jpg',
  'e14': 'assets/images/fun_run/fun_run_14.jpg',
  'e15': 'assets/images/fun_run/fun_run_15.jpg',
  'e16': 'assets/images/fun_run/fun_run_16.jpg',
  'e17': 'assets/images/fun_run/fun_run_17.jpg',
  'e18':
      'https://images.unsplash.com/photo-1777788613992-5f2655a97e72?w=900&h=600&fit=crop',
  'e19':
      'https://images.unsplash.com/photo-1727094141271-9bea5bc8c757?w=900&h=600&fit=crop',
  'e20':
      'https://images.unsplash.com/photo-1781029103015-bd978c26df57?w=900&h=600&fit=crop',
  'e21':
      'https://images.unsplash.com/photo-1758683658297-d7c2512dcb0a?w=900&h=600&fit=crop',
  'e22':
      'https://images.unsplash.com/photo-1759674861540-afed9f86f94a?w=900&h=600&fit=crop',
  'e23':
      'https://images.unsplash.com/photo-1758506971986-b0d0edebd8d5?w=900&h=600&fit=crop',
  'e24':
      'https://images.unsplash.com/photo-1759674804375-3d0c038a0a6a?w=900&h=600&fit=crop',
  'e25':
      'https://images.unsplash.com/photo-1594882645126-14020914d58d?w=900&h=600&fit=crop',
};

// Foto pelari untuk galeri event (12 foto unik, dipakai bergantian)
const _photoImages = <int, String>{
  0: 'https://images.unsplash.com/photo-1538874810-ab726f1caf84?w=900&h=600&fit=crop',
  1: 'https://images.unsplash.com/photo-1552674605-db6ffd4facb5?w=900&h=600&fit=crop',
  2: 'https://images.unsplash.com/photo-1486218119243-13301543a212?w=900&h=600&fit=crop',
  3: 'https://images.unsplash.com/photo-1461896836934-ffe607ba8211?w=900&h=600&fit=crop',
  4: 'https://images.unsplash.com/photo-1519311965067-36d3e5f33d39?w=900&h=600&fit=crop',
  5: 'https://images.unsplash.com/photo-1565728744382-61accd4aa148?w=900&h=600&fit=crop',
  6: 'https://images.unsplash.com/photo-1483721310020-03333e577078?w=900&h=600&fit=crop',
  7: 'https://images.unsplash.com/photo-1509833903111-9cb142f644e4?w=900&h=600&fit=crop',
  8: 'https://images.unsplash.com/photo-1476480862126-209bfaa8edc8?w=900&h=600&fit=crop',
  9: 'https://images.unsplash.com/photo-1517649763962-0c623066013b?w=900&h=600&fit=crop',
  10: 'https://images.unsplash.com/photo-1571008887538-b36bb32f4571?w=900&h=600&fit=crop',
  11: 'https://images.unsplash.com/photo-1530549387789-4c1017266635?w=900&h=600&fit=crop',
};

String _pic(String seed) => 'https://picsum.photos/seed/run-$seed/900/600';

RunEvent _event({
  required String id,
  required String name,
  required int daysFromNow,
  required int hour,
  required String city,
  required String venue,
  required String desc,
  required String route,
  required List<String> spots,
  required List<RaceCategory> cats,
}) {
  final now = DateTime.now();
  final d = DateTime(
    now.year,
    now.month,
    now.day,
    hour,
    0,
  ).add(Duration(days: daysFromNow));
  return RunEvent(
    id: id,
    name: name,
    description: desc,
    imageUrl: _eventImages[id] ?? _pic('run-event-$id'),
    date: d,
    city: city,
    venue: venue,
    organizer: 'Pelari Kalcer Run Community',
    routeInfo: route,
    facilities: const [
      'Jersey eksklusif',
      'Medali finisher',
      'Nomor BIB',
      'Water station',
      'Medical station',
      'Foto dokumentasi',
    ],
    photoSpots: spots,
    categories: cats,
  );
}

RaceCategory _cat(
  String id,
  String name,
  double km,
  int price,
  int quota,
  int reg,
) => RaceCategory(
  id: id,
  name: name,
  distanceKm: km,
  price: price,
  quota: quota,
  registered: reg,
);

List<RunEvent> _seedEvents() => [
  _event(
    id: 'e1',
    name: 'Surabaya Sunrise Fun Run',
    daysFromNow: 31,
    hour: 5,
    city: 'Surabaya',
    venue: 'Taman Bungkul',
    desc:
        'Lari santai menyambut matahari terbit di jantung Kota Pahlawan. Cocok untuk pemula, keluarga, dan komunitas.',
    route:
        'Start Taman Bungkul → Jl. Raya Darmo → Jl. Diponegoro → kembali ke Taman Bungkul.',
    spots: ['Start - Gerbang Taman', 'KM 1 - Jl. Raya Darmo', 'Finish Line'],
    cats: [
      _cat('e1-3k', '3K Fun Run', 3, 95000, 500, 212),
      _cat('e1-5k', '5K Fun Run', 5, 125000, 800, 530),
      _cat('e1-10k', '10K Race', 10, 175000, 400, 399),
    ],
  ),
  _event(
    id: 'e2',
    name: 'Jogja Heritage Run',
    daysFromNow: 46,
    hour: 5,
    city: 'Yogyakarta',
    venue: 'Kawasan Malioboro',
    desc:
        'Menyusuri jalan-jalan bersejarah Yogyakarta dengan suasana budaya yang kental.',
    route:
        'Malioboro → Keraton → Alun-Alun Utara → Tugu → Finish di Malioboro.',
    spots: ['Start - Malioboro', 'KM 2 - Alun-Alun', 'Finish Line'],
    cats: [
      _cat('e2-5k', '5K Fun Run', 5, 135000, 700, 150),
      _cat('e2-10k', '10K Race', 10, 185000, 500, 90),
      _cat('e2-21k', '21K Half Marathon', 21.1, 285000, 300, 40),
    ],
  ),
  _event(
    id: 'e3',
    name: 'Malang Kota Dingin Run',
    daysFromNow: 61,
    hour: 6,
    city: 'Malang',
    venue: 'Alun-Alun Tugu',
    desc: 'Udara sejuk, rute rimbun, dan finish dengan sarapan khas Malang.',
    route: 'Alun-Alun Tugu → Jl. Ijen → Jl. Semeru → Finish di Alun-Alun Tugu.',
    spots: ['Start - Alun-Alun Tugu', 'KM 1,5 - Jl. Ijen', 'Finish Line'],
    cats: [
      _cat('e3-3k', '3K Fun Run', 3, 90000, 400, 60),
      _cat('e3-5k', '5K Fun Run', 5, 120000, 600, 110),
    ],
  ),
  _event(
    id: 'e4',
    name: 'Bandung Colorful Fun Run',
    daysFromNow: 76,
    hour: 6,
    city: 'Bandung',
    venue: 'Gedung Sate',
    desc:
        'Lari penuh warna dengan color station di sepanjang rute. Bawa teman dan keluarga!',
    route:
        'Gedung Sate → Jl. Diponegoro → Lapangan Gasibu → Finish di Gedung Sate.',
    spots: [
      'Start - Gedung Sate',
      'Color Station 1',
      'Color Station 2',
      'Finish Line',
    ],
    cats: [
      _cat('e4-3k', '3K Fun Run', 3, 99000, 1000, 340),
      _cat('e4-5k', '5K Fun Run', 5, 129000, 1000, 410),
    ],
  ),
  _event(
    id: 'e5',
    name: 'Jakarta Night Glow Run',
    daysFromNow: 91,
    hour: 19,
    city: 'Jakarta',
    venue: 'Kawasan GBK Senayan',
    desc:
        'Lari malam dengan lampu neon dan musik live. Kenakan outfit glow terbaikmu.',
    route:
        'Plaza Tenggara GBK → Jl. Asia Afrika → Jl. Sudirman (sebagian) → Finish di GBK.',
    spots: ['Start - Plaza Tenggara', 'KM 2 - Neon Tunnel', 'Finish Line'],
    cats: [
      _cat('e5-5k', '5K Night Run', 5, 149000, 1200, 700),
      _cat('e5-10k', '10K Night Race', 10, 199000, 600, 220),
    ],
  ),
  _event(
    id: 'e6',
    name: 'Bali Sunset Fun Run',
    daysFromNow: 106,
    hour: 16,
    city: 'Denpasar',
    venue: 'Pantai Sanur',
    desc:
        'Lari sore menyusuri pantai dan menutup hari dengan matahari terbenam.',
    route: 'Pantai Sanur → Jalur Pedestrian Pantai → Finish di Pantai Sanur.',
    spots: ['Start - Pantai Sanur', 'KM 2 - Jalur Pantai', 'Finish Line'],
    cats: [
      _cat('e6-5k', '5K Fun Run', 5, 155000, 700, 120),
      _cat('e6-10k', '10K Race', 10, 205000, 400, 75),
    ],
  ),
  _event(
    id: 'e7',
    name: 'Pelari Kalcer Season Opening Run',
    daysFromNow: -7,
    hour: 5,
    city: 'Surabaya',
    venue: 'Monumen Kapal Selam',
    desc:
        'Event pembuka musim Pelari Kalcer. Foto-foto event sudah tersedia di menu Foto.',
    route: 'Monkasel → Jl. Pemuda → Jl. Basuki Rahmat → kembali ke Monkasel.',
    spots: [
      'Start - Gerbang Utama',
      'KM 1 - Taman',
      'KM 2,5 - Jembatan',
      'Finish Line',
    ],
    cats: [
      _cat('e7-3k', '3K Fun Run', 3, 85000, 500, 500),
      _cat('e7-5k', '5K Fun Run', 5, 110000, 500, 500),
    ],
  ),
  _event(
    id: 'e8',
    name: 'Jakarta City Marathon',
    daysFromNow: 121,
    hour: 4,
    city: 'Jakarta',
    venue: 'Silang Monas',
    desc:
        'Ajang lari jalan raya terbesar di ibu kota dengan kategori hingga Full Marathon 42K melintasi ikon Jakarta.',
    route:
        'Silang Monas → Jl. MH Thamrin → Jl. Sudirman → Bundaran HI → Finish di Monas.',
    spots: [
      'Start - Silang Monas',
      'KM 10 - Bundaran HI',
      'KM 21 - Semanggi',
      'Finish Line',
    ],
    cats: [
      _cat('e8-5k', '5K Fun Run', 5, 165000, 1500, 820),
      _cat('e8-10k', '10K City Race', 10, 225000, 1200, 640),
      _cat('e8-21k', '21K Half Marathon', 21.1, 350000, 800, 410),
      _cat('e8-42k', '42K Full Marathon', 42.2, 495000, 500, 215),
    ],
  ),
  _event(
    id: 'e9',
    name: 'Bogor Botanical Trail Run',
    daysFromNow: 136,
    hour: 6,
    city: 'Bogor',
    venue: 'Kebun Raya Bogor',
    desc:
        'Rasakan sensasi berlari di bawah kanopi pepohonan rindang dan udara pagi yang segar di Kota Hujan.',
    route:
        'Gerbang Utama Kebun Raya → Taman Astrid → Jalur Lingkar Kebun → Finish di Lapangan Utama.',
    spots: ['Start - Gerbang Utama', 'KM 2 - Taman Astrid', 'Finish Line'],
    cats: [
      _cat('e9-5k', '5K Green Run', 5, 130000, 600, 240),
      _cat('e9-10k', '10K Botanical Race', 10, 185000, 400, 175),
    ],
  ),
  _event(
    id: 'e10',
    name: 'Semarang Old Town 10K',
    daysFromNow: 151,
    hour: 5,
    city: 'Semarang',
    venue: 'Kawasan Kota Lama',
    desc:
        'Lari santai menyusuri bangunan kolonial ikonik Kota Lama Semarang dengan kuliner pagi di area finish.',
    route:
        'Taman Srigunting → Jl. Letjen Suprapto → Jl. Pemuda → Simpang Lima → Finish Kota Lama.',
    spots: ['Start - Taman Srigunting', 'KM 3 - Gereja Blenduk', 'Finish Line'],
    cats: [
      _cat('e10-3k', '3K Heritage Walk/Run', 3, 95000, 500, 180),
      _cat('e10-5k', '5K Fun Run', 5, 130000, 700, 310),
      _cat('e10-10k', '10K Old Town Race', 10, 180000, 500, 195),
    ],
  ),
  _event(
    id: 'e11',
    name: 'Bandung Highland Half Marathon',
    daysFromNow: 166,
    hour: 5,
    city: 'Bandung',
    venue: 'Taman Hutan Raya Dago',
    desc:
        'Tantang stamina di rute menanjak dataran tinggi Dago dengan pemandangan lembah Bandung yang sejuk.',
    route:
        'Tahura Dago Pakar → Jl. Ir. H. Juanda → Tebing Keraton Loop → Finish Tahura Dago.',
    spots: ['Start - Tahura Dago', 'KM 7 - Tanjakan Pakar', 'Finish Line'],
    cats: [
      _cat('e11-10k', '10K Highland Run', 10, 195000, 500, 140),
      _cat('e11-21k', '21K Half Marathon', 21.1, 310000, 400, 118),
    ],
  ),
  _event(
    id: 'e12',
    name: 'Solo Batik Fun Run',
    daysFromNow: 181,
    hour: 6,
    city: 'Solo',
    venue: 'Stadion Manahan',
    desc:
        'Fun run penuh kearifan lokal dengan jersey motif batik eksklusif dan panggung musik komunitas.',
    route:
        'Stadion Manahan → Jl. Slamet Riyadi → Gladag → kembali ke Stadion Manahan.',
    spots: [
      'Start - Stadion Manahan',
      'KM 2 - Jl. Slamet Riyadi',
      'Finish Line',
    ],
    cats: [
      _cat('e12-3k', '3K Family Fun Run', 3, 89000, 600, 205),
      _cat('e12-5k', '5K Batik Run', 5, 119000, 800, 320),
      _cat('e12-10k', '10K Solo Race', 10, 169000, 400, 98),
    ],
  ),
  _event(
    id: 'e13',
    name: 'Makassar Losari Coastal Run',
    daysFromNow: 196,
    hour: 5,
    city: 'Makassar',
    venue: 'Anjungan Pantai Losari',
    desc:
        'Berlari menyusuri garis pantai Losari dengan semilir angin laut dan panorama Centre Point of Indonesia.',
    route:
        'Anjungan Losari → Jl. Penghibur → Kawasan CPI → kembali ke Anjungan Losari.',
    spots: ['Start - Anjungan Losari', 'KM 3 - Jembatan CPI', 'Finish Line'],
    cats: [
      _cat('e13-5k', '5K Coastal Fun Run', 5, 135000, 700, 155),
      _cat('e13-10k', '10K Coastal Race', 10, 185000, 500, 88),
      _cat('e13-21k', '21K Half Marathon', 21.1, 290000, 300, 54),
    ],
  ),
  _event(
    id: 'e14',
    name: 'Medan Merdeka Fun Run',
    daysFromNow: 211,
    hour: 6,
    city: 'Medan',
    venue: 'Lapangan Merdeka Medan',
    desc:
        'Lari pagi bersama komunitas pelari Sumatera Utara melintasi bangunan bersejarah di pusat Kota Medan.',
    route:
        'Lapangan Merdeka → Jl. Balai Kota → Istana Maimun → kembali ke Lapangan Merdeka.',
    spots: ['Start - Lapangan Merdeka', 'KM 2 - Istana Maimun', 'Finish Line'],
    cats: [
      _cat('e14-3k', '3K Fun Run', 3, 89000, 500, 290),
      _cat('e14-5k', '5K Fun Run', 5, 125000, 800, 415),
      _cat('e14-10k', '10K City Race', 10, 175000, 400, 180),
    ],
  ),
  _event(
    id: 'e15',
    name: 'Palembang Ampera Bridge Run',
    daysFromNow: 226,
    hour: 5,
    city: 'Palembang',
    venue: 'Benteng Kuto Besak',
    desc:
        'Pengalaman unik melintasi Jembatan Ampera di pagi hari dengan panorama Sungai Musi yang ikonik.',
    route:
        'Benteng Kuto Besak → Jembatan Ampera → Jakabaring Loop → Finish di BKB.',
    spots: [
      'Start - Benteng Kuto Besak',
      'KM 3 - Jembatan Ampera',
      'Finish Line',
    ],
    cats: [
      _cat('e15-5k', '5K Fun Run', 5, 135000, 700, 310),
      _cat('e15-10k', '10K Musi Race', 10, 185000, 500, 210),
      _cat('e15-21k', '21K Half Marathon', 21.1, 295000, 300, 95),
    ],
  ),
  _event(
    id: 'e16',
    name: 'Balikpapan Bay Sunset Run',
    daysFromNow: 241,
    hour: 16,
    city: 'Balikpapan',
    venue: 'Pantai Kemala',
    desc:
        'Lari sore santai di tepi Teluk Balikpapan sambil menikmati angin laut dan sunset Kalimantan.',
    route:
        'Pantai Kemala → Jl. Jenderal Sudirman → Lapangan Merdeka → Finish Pantai Kemala.',
    spots: ['Start - Pantai Kemala', 'KM 2 - Tepi Teluk', 'Finish Line'],
    cats: [
      _cat('e16-5k', '5K Sunset Run', 5, 140000, 600, 190),
      _cat('e16-10k', '10K Bay Race', 10, 190000, 400, 105),
    ],
  ),
  _event(
    id: 'e17',
    name: 'Lombok Mandalika Coastal Marathon',
    daysFromNow: 256,
    hour: 5,
    city: 'Lombok',
    venue: 'Kawasan Sirkuit Mandalika',
    desc:
        'Berlari di kawasan wisata kelas dunia Mandalika dengan perpaduan lintasan aspal mulus dan bukit pantai.',
    route:
        'Pertamina Mandalika Area → Pantai Kuta Mandalika → Tanjung Aan → Finish Mandalika.',
    spots: [
      'Start - Gate Mandalika',
      'KM 10 - Pantai Kuta',
      'KM 21 - Tanjung Aan',
      'Finish Line',
    ],
    cats: [
      _cat('e17-5k', '5K Fun Run', 5, 155000, 800, 260),
      _cat('e17-10k', '10K Race', 10, 215000, 600, 175),
      _cat('e17-21k', '21K Half Marathon', 21.1, 340000, 400, 130),
      _cat('e17-42k', '42K Full Marathon', 42.2, 485000, 300, 88),
    ],
  ),
  _event(
    id: 'e18',
    name: 'Batu Apple Orchard Fun Run',
    daysFromNow: 271,
    hour: 6,
    city: 'Batu',
    venue: 'Alun-Alun Kota Batu',
    desc:
        'Fun run keluarga dengan udara pegunungan sejuk dan sajian apel segar khas Kota Wisata Batu.',
    route:
        'Alun-Alun Batu → Jl. Panglima Sudirman → Kawasan Perkebunan → Finish Alun-Alun.',
    spots: ['Start - Alun-Alun Batu', 'KM 2 - Jalur Kebun', 'Finish Line'],
    cats: [
      _cat('e18-3k', '3K Family Fun Run', 3, 90000, 500, 140),
      _cat('e18-5k', '5K Highland Run', 5, 120000, 600, 175),
    ],
  ),
  _event(
    id: 'e19',
    name: 'Manado Bunaken Seafront Run',
    daysFromNow: 286,
    hour: 5,
    city: 'Manado',
    venue: 'Kawasan Megamas Boulevard',
    desc:
        'Rute datar di sepanjang boulevard tepi laut Manado dengan latar Pulau Manado Tua yang memukau.',
    route:
        'Kawasan Megamas → Jl. Piere Tendean → Jembatan Soekarno → kembali ke Megamas.',
    spots: ['Start - Megamas', 'KM 3 - Jembatan Soekarno', 'Finish Line'],
    cats: [
      _cat('e19-5k', '5K Seafront Run', 5, 135000, 600, 110),
      _cat('e19-10k', '10K Boulevard Race', 10, 185000, 450, 72),
      _cat('e19-21k', '21K Half Marathon', 21.1, 295000, 300, 45),
    ],
  ),
  _event(
    id: 'e20',
    name: 'Pontianak Equator Fun Run',
    daysFromNow: 301,
    hour: 5,
    city: 'Pontianak',
    venue: 'Kawasan Tugu Khatulistiwa',
    desc:
        'Berlari melintasi garis nol derajat khatulistiwa bersama ribuan pelari Kalimantan Barat.',
    route:
        'Tugu Khatulistiwa → Jl. Khatulistiwa → Taman Alun Kapuas → Finish Tugu.',
    spots: ['Start - Tugu Khatulistiwa', 'KM 2 - Alun Kapuas', 'Finish Line'],
    cats: [
      _cat('e20-3k', '3K Equator Walk/Run', 3, 89000, 500, 210),
      _cat('e20-5k', '5K Fun Run', 5, 125000, 700, 340),
      _cat('e20-10k', '10K Equator Race', 10, 175000, 400, 155),
    ],
  ),
  _event(
    id: 'e21',
    name: 'Padang Beach Breeze Run',
    daysFromNow: 316,
    hour: 6,
    city: 'Padang',
    venue: 'Pantai Padang (Taplau)',
    desc:
        'Lari santai menyusuri garis pantai Samudra Hindia dengan kuliner khas Minang di area finish.',
    route:
        'Tugu IORA Pantai Padang → Jl. Samudera → Jembatan Siti Nurbaya → Finish Taplau.',
    spots: ['Start - Tugu IORA', 'KM 3 - Jembatan Siti Nurbaya', 'Finish Line'],
    cats: [
      _cat('e21-5k', '5K Beach Fun Run', 5, 129000, 600, 225),
      _cat('e21-10k', '10K Coastal Race', 10, 179000, 400, 118),
    ],
  ),
  _event(
    id: 'e22',
    name: 'Batam Barelang Bridge Half Marathon',
    daysFromNow: 331,
    hour: 5,
    city: 'Batam',
    venue: 'Jembatan 1 Barelang',
    desc:
        'Lintasan ikonik melintasi Jembatan Barelang dengan panorama gugusan pulau Kepulauan Riau.',
    route:
        'Plaza Barelang → Jembatan 1 → Pulau Nipah Loop → kembali ke Jembatan 1.',
    spots: ['Start - Plaza Barelang', 'KM 5 - Tengah Jembatan', 'Finish Line'],
    cats: [
      _cat('e22-5k', '5K Fun Run', 5, 145000, 700, 290),
      _cat('e22-10k', '10K Bridge Race', 10, 195000, 500, 185),
      _cat('e22-21k', '21K Half Marathon', 21.1, 315000, 350, 120),
    ],
  ),
  _event(
    id: 'e23',
    name: 'Samarinda Mahakam River Run',
    daysFromNow: 346,
    hour: 16,
    city: 'Samarinda',
    venue: 'Taman Tepian Mahakam',
    desc:
        'Lari sore di tepian Sungai Mahakam melewati Masjid Islamic Center yang megah.',
    route:
        'Taman Tepian Mahakam → Jl. Slamet Riyadi → Islamic Center → Finish Tepian.',
    spots: ['Start - Tepian Mahakam', 'KM 2,5 - Islamic Center', 'Finish Line'],
    cats: [
      _cat('e23-5k', '5K River Run', 5, 125000, 600, 165),
      _cat('e23-10k', '10K Mahakam Race', 10, 175000, 400, 92),
    ],
  ),
  _event(
    id: 'e24',
    name: 'Cirebon Keraton Heritage Run',
    daysFromNow: 361,
    hour: 6,
    city: 'Cirebon',
    venue: 'Alun-Alun Kejaksan',
    desc:
        'Jelajahi kawasan keraton bersejarah Cirebon sambil menikmati suasana pagi penuh kehangatan.',
    route:
        'Alun-Alun Kejaksan → Jl. Siliwangi → Keraton Kasepuhan → Finish Kejaksan.',
    spots: ['Start - Kejaksan', 'KM 2 - Keraton Kasepuhan', 'Finish Line'],
    cats: [
      _cat('e24-3k', '3K Heritage Run', 3, 85000, 500, 190),
      _cat('e24-5k', '5K Fun Run', 5, 115000, 700, 240),
      _cat('e24-10k', '10K Cirebon Race', 10, 165000, 400, 88),
    ],
  ),
  _event(
    id: 'e25',
    name: 'Jayapura Sentani Lake Marathon',
    daysFromNow: 376,
    hour: 5,
    city: 'Jayapura',
    venue: 'Dermaga Khalkote Danau Sentani',
    desc:
        'Lari maraton dengan panorama memukau Danau Sentani dan perbukitan hijau Cycloops.',
    route:
        'Dermaga Khalkote → Jl. Raya Sentani → Puncak Bukit Tungku Wiri → Finish Khalkote.',
    spots: [
      'Start - Khalkote',
      'KM 10 - Tepian Danau',
      'KM 21 - Bukit Sentani',
      'Finish Line',
    ],
    cats: [
      _cat('e25-5k', '5K Lake Fun Run', 5, 145000, 600, 150),
      _cat('e25-10k', '10K Sentani Race', 10, 195000, 450, 110),
      _cat('e25-21k', '21K Half Marathon', 21.1, 310000, 300, 75),
      _cat('e25-42k', '42K Full Marathon', 42.2, 465000, 200, 42),
    ],
  ),
];

List<EventPhoto> _seedPhotos(List<RunEvent> events) {
  final ev = events.firstWhere((e) => e.id == 'e7');
  const photographers = [
    ['raka@kalcer.app', 'Raka Pratama'],
    ['dewi@kalcer.app', 'Dewi Lestari'],
  ];
  final list = <EventPhoto>[];
  for (var i = 0; i < 24; i++) {
    final who = photographers[i % 2];
    final bibs = <String>['${1001 + (i * 3) % 30}'];
    if (i.isEven) bibs.add('${1001 + (i * 5 + 7) % 30}');
    list.add(
      EventPhoto(
        id: 'seed-photo-$i',
        eventId: ev.id,
        eventName: ev.name,
        spot: ev.photoLocations[i % ev.photoLocations.length],
        photographerEmail: who[0],
        photographerName: who[1],
        imageUrl:
            _photoImages[i % _photoImages.length] ?? _pic('runner-photo-$i'),
        bibs: bibs,
        price: 15000 + (i % 3) * 5000,
        takenAt: ev.date.add(Duration(minutes: 10 + i * 3)),
        soldCount: (i * 7) % 5,
      ),
    );
  }
  return list;
}
