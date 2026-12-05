import 'package:flutter/material.dart'
    show
        BorderRadius,
        Container,
        DropdownButton,
        DropdownMenu,
        Icons,
        Image,
        Locale,
        MaterialApp,
        Scaffold,
        Size,
        SizedBox,
        TextField,
        Text,
        ValueKey;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pelari_kalcer/core/utils/format.dart';
import 'package:pelari_kalcer/core/widgets/widgets.dart';
import 'package:pelari_kalcer/data/local/session_manager.dart';
import 'package:pelari_kalcer/data/model/models.dart';
import 'package:pelari_kalcer/data/model/user_model.dart';
import 'package:pelari_kalcer/data/repo/mock_pelari_kalcer_repository.dart';
import 'package:pelari_kalcer/features/runner/event_detail_screen.dart';
import 'package:pelari_kalcer/features/runner/events_tab.dart';
import 'package:pelari_kalcer/features/runner/photos_tab.dart';
import 'package:pelari_kalcer/features/runner/runner_cubits.dart';
import 'package:pelari_kalcer/features/photographer/upload_tab.dart';
import 'package:pelari_kalcer/data/repo/pelari_kalcer_repository.dart';

void main() {
  testWidgets('photo locations follow the selected event', (tester) async {
    final events = [
      _photoEvent(
        'event-alpha',
        'Run Alpha',
        'Start Gate → Central Park → Finish Line.',
        const ['Legacy Spot'],
      ),
      _photoEvent(
        'event-beta',
        'Run Beta',
        'Start → River Loop → Finish.',
        const ['Old Water Station'],
      ),
    ];
    final repository = _PhotoSpotsRepository(events);

    await tester.pumpWidget(
      RepositoryProvider<PelariKalcerRepository>.value(
        value: repository,
        child: MaterialApp(
          home: Scaffold(
            body: PhotosTab(
              user: const SessionUser(
                email: 'runner@example.com',
                name: 'Runner',
                role: 'runner',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final locationDropdownFinder = find.byType(DropdownButton<String>);
    var locationDropdown = tester.widget<DropdownButton<String>>(
      locationDropdownFinder,
    );
    expect(locationDropdown.onChanged, isNull);

    await tester.tap(find.byType(DropdownMenu<RunEvent>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run Alpha'));
    await tester.pumpAndSettle();

    locationDropdown = tester.widget<DropdownButton<String>>(
      locationDropdownFinder,
    );
    expect(locationDropdown.items!.map((item) => item.value), [
      '',
      'Start Gate',
      'Central Park',
      'Finish Line',
    ]);
    expect(locationDropdown.value, isNull);
    expect(
      locationDropdown.menuWidth,
      closeTo(tester.getSize(locationDropdownFinder).width + 32, 0.1),
    );

    await tester.tap(locationDropdownFinder);
    await tester.pumpAndSettle();
    expect(find.text('Start Gate'), findsOneWidget);
    expect(find.text('Central Park'), findsOneWidget);
    await tester.tap(find.text('Central Park'));
    await tester.pumpAndSettle();

    locationDropdown = tester.widget<DropdownButton<String>>(
      locationDropdownFinder,
    );
    expect(locationDropdown.value, 'Central Park');

    final eventSearch = find.byType(TextField).first;
    await tester.tap(eventSearch);
    await tester.enterText(eventSearch, 'Run Beta');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run Beta').last);
    await tester.pumpAndSettle();

    locationDropdown = tester.widget<DropdownButton<String>>(
      locationDropdownFinder,
    );
    expect(locationDropdown.items!.map((item) => item.value), [
      '',
      'Start',
      'River Loop',
      'Finish',
    ]);
    expect(locationDropdown.value, isNull);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('upload location menu is slightly narrower than its field', (
    tester,
  ) async {
    final events = [
      _photoEvent(
        'event-alpha',
        'Run Alpha',
        'Start Gate → Central Park → Finish Line.',
        const [],
      ),
    ];
    final repository = _PhotoSpotsRepository(events);

    await tester.pumpWidget(
      RepositoryProvider<PelariKalcerRepository>.value(
        value: repository,
        child: MaterialApp(
          home: Scaffold(
            body: UploadTab(
              user: const SessionUser(
                email: 'photographer@example.com',
                name: 'Photographer',
                role: 'photographer',
              ),
              onUploaded: () {},
              onCameraFilesConsumed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownMenu<RunEvent>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run Alpha'));
    await tester.pumpAndSettle();

    final locationDropdownFinder = find.byType(DropdownButton<String>);
    final locationDropdown = tester.widget<DropdownButton<String>>(
      locationDropdownFinder,
    );
    expect(
      locationDropdown.menuWidth,
      closeTo(
        tester
                .getSize(find.byKey(const ValueKey('upload-location-field')))
                .width -
                40,
        0.1,
      ),
    );
    expect(locationDropdown.borderRadius, BorderRadius.circular(20));
    expect(locationDropdown.itemHeight, 48);

    await tester.tap(locationDropdownFinder);
    await tester.pumpAndSettle();
    expect(find.text('Start Gate'), findsOneWidget);
    expect(find.text('Central Park'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bundled event cover assets load through NetImage', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NetImage('assets/images/fun_run/fun_run_01.jpg')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Events header keeps its copy and shows hanging race banner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = EventsCubit(_EmptyEventsRepository());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: EventsTab(
              user: SessionUser(
                email: 'runner@example.com',
                name: 'Runner',
                role: 'runner',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final initialError = tester.takeException();
    expect(initialError, isNull, reason: 'initial header layout');

    expect(find.text('Looking for a '), findsOneWidget);
    expect(find.text('Fun Run'), findsOneWidget);
    expect(find.text('run this week?'), findsOneWidget);
    expect(find.text('Search events, city, location...'), findsOneWidget);
    expect(find.text('Jakarta'), findsOneWidget);
    expect(find.text('5K'), findsNothing);
    expect(find.byKey(const ValueKey('events-race-stage')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('events-race-stage')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'race stage tap layout');

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  testWidgets('upcoming events do not show a registration badge', (
    tester,
  ) async {
    final event = RunEvent(
      id: 'event-test',
      name: 'Test Run',
      description: '',
      imageUrl: '',
      date: DateTime.now().add(const Duration(days: 30)),
      city: 'Jakarta',
      venue: 'GBK',
      organizer: 'Organizer',
      routeInfo: '',
      facilities: const [],
      photoSpots: const ['Start'],
      categories: [
        RaceCategory(
          id: 'category-test',
          name: '5K',
          distanceKm: 5,
          price: 100000,
          quota: 100,
        ),
      ],
    );
    final cubit = EventsCubit(_SingleEventRepository(event));
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: EventsTab(
              user: SessionUser(
                email: 'runner@example.com',
                name: 'Runner',
                role: 'runner',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Test Run'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.data == 'Pendaftaran dibuka' ||
                widget.data == 'Registration open' ||
                widget.data == 'Event tersedia untuk diikuti' ||
                widget.data == 'Events available to join'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  test('Surabaya Sunrise Fun Run is removed from mock event data', () async {
    final events = await MockPelariKalcerRepository().getEvents();
    expect(
      events.any((event) => event.name == 'Surabaya Sunrise Fun Run'),
      isFalse,
    );
  });

  testWidgets('sold-out upcoming events are not counted as open', (
    tester,
  ) async {
    final event = RunEvent(
      id: 'event-sold-out',
      name: 'Sold Out Run',
      description: '',
      imageUrl: '',
      date: DateTime.now().add(const Duration(days: 30)),
      city: 'Jakarta',
      venue: 'GBK',
      organizer: 'Organizer',
      routeInfo: '',
      facilities: const [],
      photoSpots: const ['Start'],
      categories: [
        RaceCategory(
          id: 'category-sold-out',
          name: '5K',
          distanceKm: 5,
          price: 100000,
          quota: 1,
          registered: 1,
        ),
      ],
    );
    final cubit = EventsCubit(_SingleEventRepository(event));
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: EventsTab(
              user: SessionUser(
                email: 'runner@example.com',
                name: 'Runner',
                role: 'runner',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Sold Out Run'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            (widget.data == 'Tidak ada pendaftaran terbuka' ||
                widget.data == 'No registrations open' ||
                widget.data == 'Pendaftaran dibuka' ||
                widget.data == 'Registration open'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  testWidgets('past events show registration as closed', (tester) async {
    final event = RunEvent(
      id: 'event-past',
      name: 'Past Run',
      description: '',
      imageUrl: '',
      date: DateTime.now().subtract(const Duration(days: 1)),
      city: 'Jakarta',
      venue: 'GBK',
      organizer: 'Organizer',
      routeInfo: '',
      facilities: const [],
      photoSpots: const ['Start'],
      categories: [
        RaceCategory(
          id: 'category-past',
          name: '5K',
          distanceKm: 5,
          price: 100000,
          quota: 100,
        ),
      ],
    );
    final cubit = EventsCubit(_SingleEventRepository(event));
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(
            body: EventsTab(
              user: SessionUser(
                email: 'runner@example.com',
                name: 'Runner',
                role: 'runner',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    final closedLabel = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data == 'Pendaftaran ditutup' ||
              widget.data == 'Registration closed'),
    );
    final openLabel = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          (widget.data == 'Pendaftaran dibuka' ||
              widget.data == 'Registration open'),
    );
    expect(closedLabel, findsOneWidget);
    expect(openLabel, findsNothing);
    final dateBadge = find
        .ancestor(
          of: find.byIcon(Icons.calendar_today_rounded),
          matching: find.byType(Container),
        )
        .first;
    final closedBadge = find
        .ancestor(of: closedLabel, matching: find.byType(Container))
        .first;
    final dateRect = tester.getRect(dateBadge);
    final closedRect = tester.getRect(closedBadge);
    expect(closedRect.top, greaterThan(dateRect.bottom));
    expect(closedRect.left, dateRect.left);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  testWidgets('event detail omits the registration-open badge', (tester) async {
    final event = RunEvent(
      id: 'event-test',
      name: 'Test Run',
      description: '',
      imageUrl: 'assets/images/fun_run/fun_run_01.jpg',
      date: DateTime.now().add(const Duration(days: 30)),
      city: 'Jakarta',
      venue: 'GBK',
      organizer: 'Organizer',
      routeInfo: '',
      facilities: const [],
      photoSpots: const ['Start'],
      categories: [
        RaceCategory(
          id: 'category-test',
          name: '5K',
          distanceKm: 5,
          price: 100000,
          quota: 100,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        home: Scaffold(
          body: EventDetailScreen(
            event: event,
            user: const SessionUser(
              email: 'runner@example.com',
              name: 'Runner',
              role: 'runner',
            ),
            onRegistered: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pendaftaran dibuka'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('English localization handles placeholders and formatting', () {
    expect(
      translateAppString('Sisa {count} slot', 'en', {'count': 3}),
      '3 spots left',
    );
    expect(rupiah(125000, languageCode: 'en'), 'IDR 125,000');
    expect(
      tanggalPendek(DateTime(2026, 1, 6), languageCode: 'en'),
      '6 Jan 2026',
    );
  });

  test('selected app language persists and loads', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppLocaleController.instance;
    controller.value = const Locale('id');

    await controller.setLocale(const Locale('en'));
    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('pelari_kalcer_locale'), 'en');

    controller.value = const Locale('id');
    await controller.load();
    expect(controller.value, const Locale('en'));

    await controller.setLocale(const Locale('id'));
  });

  test('rupiah memformat dengan titik ribuan', () {
    expect(rupiah(125000), 'Rp125.000');
    expect(rupiah(0), 'Gratis');
  });

  test('inisial nama', () {
    const u = SessionUser(email: 'a@b.c', name: 'Raka Pratama', role: 'runner');
    expect(u.initials, 'RP');
  });

  test(
    'profil pengguna tersimpan di sesi dan nama tetap dapat diperbarui',
    () async {
      SharedPreferences.setMockInitialValues({});
      await SessionManager.saveSession(
        email: 'raka@example.com',
        name: 'Raka Pratama',
        role: 'runner',
      );

      await SessionManager.updateProfile(
        name: 'Raka Baru',
        profileImagePath: '/profile_photos/raka.jpg',
      );
      await SessionManager.updateProfile(name: 'Raka Final');

      final user = await SessionManager.currentUser();
      expect(user?['name'], 'Raka Final');
      expect(user?['profileImagePath'], '/profile_photos/raka.jpg');
    },
  );

  test('mock: foto BIB 1001 ditemukan di event lampau', () async {
    final repo = MockPelariKalcerRepository();
    final events = await repo.getEvents();
    final past = events.firstWhere((e) => e.isPast);
    final photos = await repo.searchPhotos(
      userEmail: 'x@y.z',
      eventId: past.id,
      bib: '1001',
    );
    expect(photos, isNotEmpty);
  });

  test('mock: setiap event memakai gambar lari yang berbeda', () async {
    final events = await MockPelariKalcerRepository().getEvents();
    final imageUrls = events.map((event) => event.imageUrl).toSet();
    final localAssets = events
        .where((event) => event.imageUrl.startsWith('assets/images/fun_run/'))
        .toList();

    expect(events, hasLength(24));
    expect(imageUrls, hasLength(events.length));
    expect(localAssets, hasLength(16));
  });

  test('mock: pendaftaran memberi BIB dan mencegah duplikat', () async {
    final repo = MockPelariKalcerRepository();
    final event = (await repo.getEvents()).firstWhere(
      (e) => !e.isPast && e.categories.length > 1,
    );
    final cat = event.registrationCategory!;
    expect(cat.price, event.registrationPrice);
    final reg = await repo.registerForEvent(
      userEmail: 'x@y.z',
      userName: 'X',
      event: event,
      category: cat,
      jerseySize: 'M',
      paymentMethod: 'QRIS',
    );
    expect(reg.bib, isNotEmpty);
    expect(reg.amount, event.registrationPrice);
    expect(
      () => repo.registerForEvent(
        userEmail: 'x@y.z',
        userName: 'X',
        event: event,
        category: cat,
        jerseySize: 'M',
        paymentMethod: 'QRIS',
      ),
      throwsException,
    );
  });

  test('mock: penyelenggara membuat event yang tampil untuk pelari', () async {
    final repo = MockPelariKalcerRepository();
    final event = await repo.createEvent(
      organizerEmail: 'organizer@example.com',
      organizerName: 'Organizer Test',
      event: RunEvent(
        id: '',
        name: 'Kalcer Organizer Run',
        description: 'Event baru',
        imageUrl: 'assets/images/fun_run/fun_run_01.jpg',
        date: DateTime.now().add(const Duration(days: 30)),
        city: 'Jakarta',
        venue: 'GBK',
        organizer: 'Organizer Test',
        routeInfo: '5K',
        facilities: const ['Medical station', 'Nomor BIB'],
        photoSpots: const ['Start', 'Finish'],
        categories: [
          RaceCategory(
            id: 'category-1',
            name: '5K',
            distanceKm: 5,
            price: 150000,
            quota: 500,
          ),
        ],
      ),
    );

    final events = await repo.getEvents();
    expect(event.name, 'Kalcer Organizer Run');
    expect(events.any((e) => e.id == event.id), isTrue);
  });

  test('mock: perubahan event tersinkron ke daftar dan tiket pelari', () async {
    final repo = MockPelariKalcerRepository();
    final organizerEmail = 'organizer@example.com';
    const organizerName = 'Organizer Test';
    final created = await repo.createEvent(
      organizerEmail: organizerEmail,
      organizerName: organizerName,
      event: _organizerEvent(),
    );
    await repo.registerForEvent(
      userEmail: 'runner@example.com',
      userName: 'Runner',
      event: created,
      category: created.categories.first,
      jerseySize: 'M',
      paymentMethod: 'QRIS',
    );

    final updated = await repo.updateEvent(
      organizerEmail: organizerEmail,
      organizerName: organizerName,
      event: RunEvent(
        id: created.id,
        name: 'Updated Kalcer Run',
        description: 'Updated details',
        imageUrl: created.imageUrl,
        date: DateTime.now().add(const Duration(days: 45)),
        city: 'Bandung',
        venue: 'Gasibu',
        organizer: organizerName,
        routeInfo: 'Updated route',
        facilities: const ['Medical station'],
        photoSpots: const ['Finish'],
        categories: [
          RaceCategory(
            id: created.categories.first.id,
            name: 'Updated 5K',
            distanceKm: 5,
            price: 175000,
            quota: 20,
          ),
        ],
      ),
    );

    final visibleToRunners = await repo.getEvents();
    final [ticket] = await repo.getMyRegistrations('runner@example.com');
    expect(
      visibleToRunners.singleWhere((event) => event.id == created.id).name,
      updated.name,
    );
    expect(updated.categories.first.registered, 1);
    expect(ticket.eventName, updated.name);
    expect(ticket.eventDate, updated.date);
    expect(ticket.venue, updated.venue);
    expect(ticket.city, updated.city);
    expect(ticket.categoryName, 'Updated 5K');
    await expectLater(
      repo.deleteEvent(
        organizerEmail: organizerEmail,
        organizerName: organizerName,
        eventId: created.id,
      ),
      throwsException,
    );
  });

  test('mock: event terhapus tidak lagi tampil untuk pelari', () async {
    final repo = MockPelariKalcerRepository();
    const organizerEmail = 'organizer@example.com';
    const organizerName = 'Organizer Test';
    final created = await repo.createEvent(
      organizerEmail: organizerEmail,
      organizerName: organizerName,
      event: _organizerEvent(),
    );

    await repo.deleteEvent(
      organizerEmail: organizerEmail,
      organizerName: organizerName,
      eventId: created.id,
    );

    expect(
      (await repo.getEvents()).any((event) => event.id == created.id),
      isFalse,
    );
    expect(
      (await repo.getOrganizerEvents(
        organizerEmail: organizerEmail,
        organizerName: organizerName,
      )).any((event) => event.id == created.id),
      isFalse,
    );
  });
}

RunEvent _organizerEvent() => RunEvent(
  id: '',
  name: 'Kalcer Organizer Run',
  description: 'Event organizer',
  imageUrl: 'assets/images/fun_run/fun_run_01.jpg',
  date: DateTime.now().add(const Duration(days: 30)),
  city: 'Jakarta',
  venue: 'GBK',
  organizer: 'Organizer Test',
  routeInfo: '5K',
  facilities: const ['Medical station'],
  photoSpots: const ['Start'],
  categories: [
    RaceCategory(
      id: 'organizer-category',
      name: '5K',
      distanceKm: 5,
      price: 150000,
      quota: 10,
    ),
  ],
);

class _EmptyEventsRepository extends MockPelariKalcerRepository {
  @override
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm}) async {
    return const [];
  }
}

class _SingleEventRepository extends MockPelariKalcerRepository {
  final RunEvent event;
  _SingleEventRepository(this.event);

  @override
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm}) async {
    return [event];
  }
}

RunEvent _photoEvent(
  String id,
  String name,
  String routeInfo,
  List<String> photoSpots,
) => RunEvent(
  id: id,
  name: name,
  description: '',
  imageUrl: '',
  date: DateTime.now().add(const Duration(days: 30)),
  city: 'Jakarta',
  venue: 'GBK',
  organizer: 'Organizer',
  routeInfo: routeInfo,
  facilities: const [],
  photoSpots: photoSpots,
  categories: const [],
);

class _PhotoSpotsRepository extends MockPelariKalcerRepository {
  final List<RunEvent> events;
  _PhotoSpotsRepository(this.events);

  @override
  Future<List<RunEvent>> getEvents({String query = '', int? distanceKm}) async {
    return events;
  }
}
