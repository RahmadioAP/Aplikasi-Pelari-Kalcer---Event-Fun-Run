import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_config.dart';
import 'core/localization/app_localizations.dart';
import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'data/local/app_database.dart';
import 'data/local/auth_local_data_source.dart';
import 'data/repo/auth_repository.dart';
import 'data/repo/pelari_kalcer_repository.dart';
import 'data/repo/mock_pelari_kalcer_repository.dart';
import 'data/repo/remote_pelari_kalcer_repository.dart';
import 'features/app_routes.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/auth/sign_up_screen.dart';
import 'features/home_gate.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.load();
  await AppLocaleController.instance.load();

  final localAuthDataSource = AppConfig.useMock
      ? AuthLocalDataSource(await AppDatabase.instance.database)
      : null;
  final api = AppConfig.useMock ? null : ApiClient.create();
  final authRepository = AuthRepository(localAuthDataSource, dio: api);
  final PelariKalcerRepository pelariKalcerRepository = AppConfig.useMock
      ? MockPelariKalcerRepository()
      : RemotePelariKalcerRepository(api!);

  runApp(
    PelariKalcerApp(
      authRepository: authRepository,
      sessionRepository: SessionRepository(),
      pelariKalcerRepository: pelariKalcerRepository,
    ),
  );
}

class PelariKalcerApp extends StatelessWidget {
  final AuthRepository authRepository;
  final SessionRepository sessionRepository;
  final PelariKalcerRepository pelariKalcerRepository;

  const PelariKalcerApp({
    super.key,
    required this.authRepository,
    required this.sessionRepository,
    required this.pelariKalcerRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<SessionRepository>.value(value: sessionRepository),
        RepositoryProvider<PelariKalcerRepository>.value(
          value: pelariKalcerRepository,
        ),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeController.instance,
        builder: (_, themeMode, __) => ValueListenableBuilder<Locale>(
          valueListenable: AppLocaleController.instance,
          builder: (_, locale, __) => MaterialApp(
            title: 'Pelari Kalcer',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            locale: locale,
            supportedLocales: AppLocaleController.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            initialRoute: AppRoutes.splash,
            onGenerateRoute: (settings) {
              final Widget page = switch (settings.name) {
                AppRoutes.splash => const SplashScreen(),
                AppRoutes.onboarding => const OnboardingScreen(),
                AppRoutes.signIn => const SignInScreen(),
                AppRoutes.signUp => const SignUpScreen(),
                AppRoutes.home => const HomeGate(),
                _ => const SplashScreen(),
              };
              if (settings.arguments == 'from_splash') {
                return PageRouteBuilder<void>(
                  settings: settings,
                  pageBuilder: (_, __, ___) => page,
                  transitionDuration: const Duration(milliseconds: 280),
                  transitionsBuilder: (_, animation, __, child) =>
                      FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOut,
                        ),
                        child: child,
                      ),
                );
              }
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => page,
              );
            },
          ),
        ),
      ),
    );
  }
}
