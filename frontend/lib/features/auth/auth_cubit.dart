import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/load_cubit.dart';
import '../../data/repo/auth_repository.dart';

enum AuthStatus { idle, loading, success, failure }

class AuthState {
  final AuthStatus status;
  final String? message;
  const AuthState(this.status, [this.message]);
}

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository auth;
  final SessionRepository session;
  AuthCubit(this.auth, this.session) : super(const AuthState(AuthStatus.idle));

  Future<void> signIn(String email, String password, bool remember) async {
    emit(const AuthState(AuthStatus.loading));
    try {
      await auth.signIn(email, password);
      await session.saveRememberMe(remember, email.trim().toLowerCase(), password);
      emit(const AuthState(AuthStatus.success));
    } catch (e) {
      emit(AuthState(AuthStatus.failure, errorMessage(e)));
    }
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    emit(const AuthState(AuthStatus.loading));
    try {
      await auth.signUp(name: name, email: email, password: password, role: role);
      await auth.signIn(email, password); // langsung login setelah daftar
      emit(const AuthState(AuthStatus.success));
    } catch (e) {
      emit(AuthState(AuthStatus.failure, errorMessage(e)));
    }
  }
}
