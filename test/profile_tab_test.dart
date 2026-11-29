import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'package:pelari_kalcer/data/local/auth_local_data_source.dart';
import 'package:pelari_kalcer/data/model/user_model.dart';
import 'package:pelari_kalcer/data/repo/auth_repository.dart';
import 'package:pelari_kalcer/data/repo/mock_pelari_kalcer_repository.dart';
import 'package:pelari_kalcer/features/profile/profile_tab.dart';

void main() {
  testWidgets('saving profile name closes the editor without widget errors', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final authRepository = _TestAuthRepository();

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>.value(value: authRepository),
          RepositoryProvider.value(value: MockPelariKalcerRepository()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ProfileTab(
              user: SessionUser(
                email: 'photo@example.com',
                name: 'Old Name',
                role: UserRole.photographer,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Updated Name');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(authRepository.savedName, 'Updated Name');
    expect(find.text('Updated Name'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _TestAuthRepository extends AuthRepository {
  _TestAuthRepository() : super(AuthLocalDataSource(_UnusedDatabase()));

  String? savedName;

  @override
  Future<void> updateProfile({
    required String email,
    required String name,
    String? profileImagePath,
  }) async {
    savedName = name;
  }
}

class _UnusedDatabase implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
