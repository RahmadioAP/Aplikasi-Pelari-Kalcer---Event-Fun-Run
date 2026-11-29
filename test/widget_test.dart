import 'package:flutter/material.dart' show Image, Locale, MaterialApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pelari_kalcer/core/utils/format.dart';
import 'package:pelari_kalcer/core/widgets/widgets.dart';
import 'package:pelari_kalcer/data/local/session_manager.dart';
import 'package:pelari_kalcer/data/model/models.dart';
import 'package:pelari_kalcer/data/model/user_model.dart';
import 'package:pelari_kalcer/data/repo/mock_pelari_kalcer_repository.dart';

void main() {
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

    expect(events, hasLength(25));
    expect(imageUrls, hasLength(events.length));
    expect(localAssets, hasLength(17));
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
}
