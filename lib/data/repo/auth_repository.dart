import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../../core/app_config.dart';
import '../local/auth_local_data_source.dart';
import '../local/session_manager.dart';
import '../model/user_model.dart';

/// Autentikasi backend bila Dio tersedia, atau SQLite untuk mode mock.
/// Hash SHA-256 lokal hanya digunakan oleh mode mock; backend memakai scrypt.
class AuthRepository {
  final AuthLocalDataSource? _local;
  final Dio? _dio;
  AuthRepository(this._local, {Dio? dio}) : _dio = dio;

  AuthLocalDataSource get _localDataSource {
    final local = _local;
    if (local == null) {
      throw StateError('Local authentication is unavailable in backend mode.');
    }
    return local;
  }

  String _hash(String pw) =>
      sha256.convert(utf8.encode('pelari_kalcer::$pw')).toString();

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final mail = email.trim().toLowerCase();
    if (_dio case final dio?) {
      await dio.post(
        '/auth/register',
        data: {
          'name': name.trim(),
          'email': mail,
          'password': password,
          'role': role,
        },
      );
      return;
    }
    final local = _localDataSource;
    if (await local.byEmail(mail) != null) {
      throw Exception('Email sudah terdaftar. Silakan masuk.');
    }
    final user = UserModel(
      fullName: name.trim(),
      email: mail,
      passwordHash: _hash(password),
      role: role,
    );
    await local.insert(user);
  }

  Future<void> signIn(String email, String password) async {
    if (_dio case final dio?) {
      final response = await dio.post(
        '/auth/login',
        data: {'email': email.trim().toLowerCase(), 'password': password},
      );
      final responseBody = response.data as Map<String, dynamic>;
      final data = responseBody['data'] as Map<String, dynamic>;
      final user = data['user'] as Map<String, dynamic>;
      await SessionManager.saveSession(
        email: user['email'] as String,
        name: user['name'] as String,
        role: user['role'] as String,
        accessToken: data['token'] as String,
      );
      return;
    }

    final user = await _localDataSource.byEmail(email.trim().toLowerCase());
    if (user == null || user.passwordHash != _hash(password)) {
      throw Exception('Email atau kata sandi salah.');
    }
    await SessionManager.saveSession(
      email: user.email,
      name: user.fullName,
      role: user.role,
      profileImagePath: user.profileImagePath,
    );
  }

  Future<void> updateProfile({
    required String email,
    required String name,
    String? profileImagePath,
  }) async {
    if (_dio case final dio?) {
      await dio.put('/auth/me', data: {'name': name});
    } else {
      await _localDataSource.updateProfile(
        email: email,
        name: name,
        profileImagePath: profileImagePath,
      );
    }
    await SessionManager.updateProfile(
      name: name,
      profileImagePath: profileImagePath,
    );
  }
}

class SessionRepository {
  Future<bool> isLoggedIn() async {
    if (!AppConfig.useMock) {
      final token = await SessionManager.accessToken();
      if (token == null || token.isEmpty) return false;
    }
    return SessionManager.isLoggedIn();
  }

  Future<SessionUser?> currentUser() async {
    final m = await SessionManager.currentUser();
    if (m == null) return null;
    return SessionUser(
      email: m['email']!,
      name: m['name']!,
      role: m['role']!,
      profileImagePath: m['profileImagePath'],
    );
  }

  Future<void> setRole(String role) => SessionManager.setRole(role);
  Future<void> logout() => SessionManager.logout();
  Future<bool> hasSeenOnboarding() => SessionManager.hasSeenOnboarding();
  Future<void> setOnboardingSeen() => SessionManager.setOnboardingSeen();

  Future<void> saveRememberMe(bool remember, String email, String password) =>
      SessionManager.saveRememberMe(
        rememberMe: remember,
        email: email,
        password: password,
      );

  Future<Map<String, String>?> rememberedCredentials() =>
      SessionManager.rememberedCredentials();
}
