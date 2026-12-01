import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pelari_kalcer/data/model/models.dart';
import 'package:pelari_kalcer/data/model/user_model.dart';
import 'package:pelari_kalcer/data/repo/mock_pelari_kalcer_repository.dart';
import 'package:pelari_kalcer/data/repo/pelari_kalcer_repository.dart';
import 'package:pelari_kalcer/features/organizer/organizer_shell.dart';

void main() {
  testWidgets('organizer can inspect, edit, and delete an event', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = MockPelariKalcerRepository();
    final creation = repository.createEvent(
      organizerEmail: 'organizer@example.com',
      organizerName: 'Test Organizer',
      event: RunEvent(
        id: '',
        name: 'Organizer Test Run',
        description: 'Original event details',
        imageUrl: 'assets/images/fun_run/fun_run_01.jpg',
        date: DateTime.now().add(const Duration(days: 30)),
        city: 'Jakarta',
        venue: 'GBK',
        organizer: 'Test Organizer',
        routeInfo: 'Start and finish at GBK',
        facilities: const ['Water station'],
        photoSpots: const ['Start'],
        categories: [
          RaceCategory(
            id: 'organizer-category',
            name: '5K',
            distanceKm: 5,
            price: 150000,
            quota: 100,
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await creation;

    await tester.pumpWidget(
      RepositoryProvider<PelariKalcerRepository>.value(
        value: repository,
        child: MaterialApp(
          locale: const Locale('en'),
          home: const OrganizerShell(
            user: SessionUser(
              email: 'organizer@example.com',
              name: 'Test Organizer',
              role: 'organizer',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Organizer Test Run'), findsOneWidget);
    await tester.tap(find.text('Organizer Test Run'));
    await tester.pumpAndSettle();
    expect(find.text('Event details'), findsOneWidget);
    expect(find.text('Original event details'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Start and finish at GBK'), findsOneWidget);
    expect(find.text('5K • 5.0 km'), findsOneWidget);

    await tester.tap(find.text('Edit event'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Event'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Updated Organizer Run',
    );
    await tester.scrollUntilVisible(
      find.text('Save changes'),
      400,
      scrollable: find.ancestor(
        of: find.byType(ListView).last,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Save changes'));
    await tester.pump(const Duration(milliseconds: 800));
    final updatedEventsFuture = repository.getEvents();
    await tester.pump(const Duration(milliseconds: 400));
    final updatedEvents = await updatedEventsFuture;
    await tester.pump();
    expect(find.text('Updated Organizer Run'), findsOneWidget);
    expect(
      updatedEvents.any((event) => event.name == 'Updated Organizer Run'),
      isTrue,
    );

    await tester.tap(find.text('Updated Organizer Run'));
    await tester.pumpAndSettle();
    final deleteAction = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('Delete event'),
        matching: find.byType(TextButton),
      ),
    );
    deleteAction.onPressed?.call();
    await tester.pumpAndSettle();
    expect(find.text('Delete event?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Updated Organizer Run'), findsNothing);
    final remainingEventsFuture = repository.getEvents();
    await tester.pump(const Duration(milliseconds: 400));
    final remainingEvents = await remainingEventsFuture;
    expect(
      remainingEvents.any((event) => event.name == 'Updated Organizer Run'),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });
}
