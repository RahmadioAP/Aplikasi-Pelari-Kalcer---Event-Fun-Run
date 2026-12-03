import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pelari_kalcer/data/model/models.dart';
import 'package:pelari_kalcer/data/model/user_model.dart';
import 'package:pelari_kalcer/data/repo/mock_pelari_kalcer_repository.dart';
import 'package:pelari_kalcer/features/runner/events_tab.dart';
import 'package:pelari_kalcer/features/runner/runner_cubits.dart';

class _EmptyEventsRepo extends MockPelariKalcerRepository {
  @override
  Future<List<RunEvent>> getEvents({
    String query = '',
    int? distanceKm,
  }) async => const [];
}

void main() {
  testWidgets(
    'EventsTab header animates color, track, and runner icon interactively',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cubit = EventsCubit(_EmptyEventsRepo());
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

      final runnerFinder = find.byKey(const ValueKey('events-header-runner'));
      expect(runnerFinder, findsOneWidget);

      await tester.tap(runnerFinder);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      await tester.tap(find.text('10K'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(cubit.distance, 10);

      await tester.tap(find.text('Jakarta'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await cubit.close();
    },
  );

  testWidgets('EventsTab header handles disableAnimations cleanly', (
    tester,
  ) async {
    final cubit = EventsCubit(_EmptyEventsRepo());
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: BlocProvider.value(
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
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const ValueKey('events-header-runner')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}
