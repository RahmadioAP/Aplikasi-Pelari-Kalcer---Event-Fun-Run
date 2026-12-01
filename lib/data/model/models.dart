/// Model data Pelari Kalcer. Format JSON = kontrak API (lihat docs/API.md).

class RaceCategory {
  final String id;
  final String name; // contoh: "5K Fun Run"
  final double distanceKm;
  final int price;
  final int quota;
  int registered; // mutable agar mode dummy bisa menambah peserta

  RaceCategory({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.price,
    required this.quota,
    this.registered = 0,
  });

  int get remaining => quota - registered;
  bool get soldOut => remaining <= 0;

  factory RaceCategory.fromJson(Map<String, dynamic> j) => RaceCategory(
    id: j['id'].toString(),
    name: j['name'] as String,
    distanceKm: (j['distanceKm'] as num).toDouble(),
    price: (j['price'] as num).toInt(),
    quota: (j['quota'] as num).toInt(),
    registered: (j['registered'] as num? ?? 0).toInt(),
  );
}

class RunEvent {
  final String id;
  final String name;
  final String description;
  final String imageUrl;
  final DateTime date;
  final String city;
  final String venue;
  final String organizer;
  final String routeInfo;
  final List<String> facilities;
  final List<String> photoSpots; // titik pemotretan fotografer
  final List<RaceCategory> categories;

  const RunEvent({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.date,
    required this.city,
    required this.venue,
    required this.organizer,
    required this.routeInfo,
    required this.facilities,
    required this.photoSpots,
    required this.categories,
  });

  bool get isPast => date.isBefore(DateTime.now());

  List<String> get photoLocations {
    final points = routePointsFromInfo(routeInfo);
    return points.isNotEmpty ? points : photoSpots;
  }

  RaceCategory? get registrationCategory {
    if (categories.isEmpty) return null;
    return categories.reduce((a, b) => a.price <= b.price ? a : b);
  }

  int get registrationPrice => registrationCategory?.price ?? 0;
  int get startingPrice => registrationPrice;

  factory RunEvent.fromJson(Map<String, dynamic> j) => RunEvent(
    id: j['id'].toString(),
    name: j['name'] as String,
    description: j['description'] as String? ?? '',
    imageUrl: j['imageUrl'] as String? ?? '',
    date: DateTime.parse(j['date'] as String).toLocal(),
    city: j['city'] as String? ?? '',
    venue: j['venue'] as String? ?? '',
    organizer: j['organizer'] as String? ?? '',
    routeInfo: j['routeInfo'] as String? ?? '',
    facilities: List<String>.from(j['facilities'] as List? ?? const []),
    photoSpots: List<String>.from(j['photoSpots'] as List? ?? const []),
    categories: (j['categories'] as List? ?? const [])
        .map((e) => RaceCategory.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

List<String> routePointsFromInfo(String routeInfo) {
  final separators = RegExp(r'\s*(?:→|->|➜|⇒)\s*|\s+[-–—]\s+');
  if (!separators.hasMatch(routeInfo)) return const [];

  final points = <String>[];
  final seen = <String>{};
  for (final segment in routeInfo.split(separators)) {
    final point = segment
        .trim()
        .replaceAll(RegExp(r'^[,.;:]+|[,.;:]+$'), '')
        .trim();
    if (point.isNotEmpty && seen.add(point.toLowerCase())) {
      points.add(point);
    }
  }
  return points;
}

class Registration {
  final String id;
  final String eventId;
  final String eventName;
  final DateTime eventDate;
  final String venue;
  final String city;
  final String categoryName;
  final String bib;
  final String runnerName;
  final String runnerEmail;
  final String jerseySize;
  final int amount;
  final String paymentMethod;
  final String code; // isi QR tiket
  final DateTime createdAt;

  const Registration({
    required this.id,
    required this.eventId,
    required this.eventName,
    required this.eventDate,
    required this.venue,
    required this.city,
    required this.categoryName,
    required this.bib,
    required this.runnerName,
    required this.runnerEmail,
    required this.jerseySize,
    required this.amount,
    required this.paymentMethod,
    required this.code,
    required this.createdAt,
  });

  factory Registration.fromJson(Map<String, dynamic> j) => Registration(
    id: j['id'].toString(),
    eventId: j['eventId'].toString(),
    eventName: j['eventName'] as String,
    eventDate: DateTime.parse(j['eventDate'] as String).toLocal(),
    venue: j['venue'] as String? ?? '',
    city: j['city'] as String? ?? '',
    categoryName: j['categoryName'] as String,
    bib: j['bib'].toString(),
    runnerName: j['runnerName'] as String? ?? '',
    runnerEmail: j['runnerEmail'] as String? ?? '',
    jerseySize: j['jerseySize'] as String? ?? '-',
    amount: (j['amount'] as num).toInt(),
    paymentMethod: j['paymentMethod'] as String? ?? '-',
    code: j['code'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
  );
}

class EventPhoto {
  final String id;
  final String eventId;
  final String eventName;
  final String spot; // titik lokasi pemotretan
  final String photographerEmail;
  final String photographerName;
  final String
  imageUrl; // URL pratinjau (backend sebaiknya menyajikan versi kecil)
  final List<String> bibs; // nomor BIB yang terlihat di foto
  final int price;
  final DateTime takenAt;
  final int soldCount;
  final bool hidden; // disembunyikan karena permintaan privasi
  final bool purchased; // sudah dibeli oleh user yang sedang login
  final bool available; // masih tersedia sebagai stok aktif fotografer

  const EventPhoto({
    required this.id,
    required this.eventId,
    required this.eventName,
    required this.spot,
    required this.photographerEmail,
    required this.photographerName,
    required this.imageUrl,
    required this.bibs,
    required this.price,
    required this.takenAt,
    this.soldCount = 0,
    this.hidden = false,
    this.purchased = false,
    this.available = true,
  });

  EventPhoto copyWith({
    int? soldCount,
    bool? hidden,
    bool? purchased,
    bool? available,
  }) => EventPhoto(
    id: id,
    eventId: eventId,
    eventName: eventName,
    spot: spot,
    photographerEmail: photographerEmail,
    photographerName: photographerName,
    imageUrl: imageUrl,
    bibs: bibs,
    price: price,
    takenAt: takenAt,
    soldCount: soldCount ?? this.soldCount,
    hidden: hidden ?? this.hidden,
    purchased: purchased ?? this.purchased,
    available: available ?? this.available,
  );

  factory EventPhoto.fromJson(Map<String, dynamic> j) => EventPhoto(
    id: j['id'].toString(),
    eventId: j['eventId'].toString(),
    eventName: j['eventName'] as String? ?? '',
    spot: j['spot'] as String? ?? '',
    photographerEmail: j['photographerEmail'] as String? ?? '',
    photographerName: j['photographerName'] as String? ?? '',
    imageUrl: j['imageUrl'] as String,
    bibs: List<String>.from(j['bibs'] as List? ?? const []),
    price: (j['price'] as num).toInt(),
    takenAt: DateTime.parse(j['takenAt'] as String).toLocal(),
    soldCount: (j['soldCount'] as num? ?? 0).toInt(),
    hidden: j['hidden'] as bool? ?? false,
    purchased: j['purchased'] as bool? ?? false,
    available: j['available'] as bool? ?? true,
  );
}

class PhotoOrder {
  final String id;
  final int total;
  final int photoCount;
  final String paymentMethod;
  final DateTime createdAt;

  const PhotoOrder({
    required this.id,
    required this.total,
    required this.photoCount,
    required this.paymentMethod,
    required this.createdAt,
  });

  factory PhotoOrder.fromJson(Map<String, dynamic> j) => PhotoOrder(
    id: j['id'].toString(),
    total: (j['total'] as num).toInt(),
    photoCount: (j['photoCount'] as num).toInt(),
    paymentMethod: j['paymentMethod'] as String? ?? '-',
    createdAt: DateTime.parse(j['createdAt'] as String).toLocal(),
  );
}

class PhotographerStats {
  final int totalPhotos;
  final int totalSold;
  final int grossRevenue;
  final int netRevenue;

  const PhotographerStats({
    required this.totalPhotos,
    required this.totalSold,
    required this.grossRevenue,
    required this.netRevenue,
  });

  factory PhotographerStats.fromJson(Map<String, dynamic> j) =>
      PhotographerStats(
        totalPhotos: (j['totalPhotos'] as num).toInt(),
        totalSold: (j['totalSold'] as num).toInt(),
        grossRevenue: (j['grossRevenue'] as num).toInt(),
        netRevenue: (j['netRevenue'] as num).toInt(),
      );
}

class PhotoReportReasons {
  static const hideMe = 'Saya ada di foto ini dan ingin foto disembunyikan';
  static const inappropriate = 'Foto tidak pantas / melanggar privasi';
  static const wrongBib = 'Nomor BIB salah / bukan saya';
  static const all = [inappropriate, wrongBib];
}
