import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pelari_kalcer/core/localization/app_localizations.dart';
import 'package:pelari_kalcer/data/repo/auth_repository.dart';
import 'package:pelari_kalcer/features/auth/running_track_banner.dart';
import 'package:pelari_kalcer/features/auth/sign_in_screen.dart';
import 'package:pelari_kalcer/features/auth/sign_up_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSessionRepository extends SessionRepository {
  @override
  Future<Map<String, String>?> rememberedCredentials() async => null;
}

Widget _wrapAuthPage(Widget child, {bool disableAnimations = false}) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<AuthRepository>.value(value: AuthRepository(null)),
      RepositoryProvider<SessionRepository>.value(
        value: _FakeSessionRepository(),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('id'),
      supportedLocales: AppLocaleController.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: disableAnimations),
        child: inner!,
      ),
      home: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'RunningLoginHeader supports tap jump and drag without overlay text pills',
    (tester) async {
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RunningLoginHeader(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Text('Header', style: TextStyle(color: Colors.white)),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Jog'), findsNothing);
      expect(find.text('Tempo'), findsNothing);
      expect(find.text('Sprint'), findsNothing);
      expect(find.text('Tap or drag runner'), findsNothing);
      expect(find.text('Ketuk / geser pelari'), findsNothing);

      final trackFinder = find.byKey(const ValueKey('running-track-canvas'));
      expect(trackFinder, findsOneWidget);
      await tester.tap(trackFinder);
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      await tester.drag(trackFinder, const Offset(70, 0));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SignInScreen integrates interactive running arena without overlay pills',
    (tester) async {
      await tester.pumpWidget(_wrapAuthPage(const SignInScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RunningLoginHeader), findsOneWidget);
      expect(find.text('Selamat datang!'), findsOneWidget);
      expect(find.text('Jog'), findsNothing);
      expect(find.text('Ketuk / geser pelari'), findsNothing);

      await tester.enterText(
        find.byType(TextFormField).first,
        'pelari@kalcer.id',
      );
      await tester.enterText(find.byType(TextFormField).last, '123456');
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('running-track-canvas')));
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SignUpScreen does not render RunningLoginHeader', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapAuthPage(const SignUpScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RunningLoginHeader), findsNothing);
    expect(find.text('Buat akun Pelari Kalcer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RunningLoginHeader handles disableAnimations cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapAuthPage(const SignInScreen(), disableAnimations: true),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(RunningLoginHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
