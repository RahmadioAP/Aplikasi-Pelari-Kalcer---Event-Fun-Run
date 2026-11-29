import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../local/auth_local_data_source.dart';
import '../local/session_manager.dart';
import '../model/user_model.dart';

/// Autentikasi lokal (SQLite) + sesi.
///
/// Catatan: saat backend REST siap, ganti signIn/signUp agar memanggil API
/// (mis. POST /auth/login) dan simpan token. Kata sandi di sini sudah di-hash
/// (SHA-256 + prefix), tetapi untuk produksi pakai hash dengan salt di server.
class AuthRepository {
  final AuthLocalDataSource _local;
  AuthRepository(this._local);

  String _hash(String pw) =>
      sha256.convert(utf8.encode('pelari_kalcer::$pw')).toString();

  Future<UserModel> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final mail = email.trim().toLowerCase();
    if (await _local.byEmail(mail) != null) {
      throw Exception('Email sudah terdaftar. Silakan masuk.');
    }
    final user = UserModel(
      fullName: name.trim(),
      email: mail,
      passwordHash: _hash(password),
      role: role,
    );
    await _local.insert(user);
    return user;
  }

  Future<UserModel> signIn(String email, String password) async {
    final user = await _local.byEmail(email.trim().toLowerCase());
    if (user == null || user.passwordHash != _hash(password)) {
      throw Exception('Email atau kata sandi salah.');
    }
    await SessionManager.saveSession(
      email: user.email,
      name: user.fullName,
      role: user.role,
      profileImagePath: user.profileImagePath,
    );
    return user;
  }

  Future<void> updateProfile({
    required String email,
    required String name,
    String? profileImagePath,
  }) async {
    await _local.updateProfile(
      email: email,
      name: name,
      profileImagePath: profileImagePath,
    );
    await SessionManager.updateProfile(
      name: name,
      profileImagePath: profileImagePath,
    );
  }
}

class SessionRepository {
  Future<bool> isLoggedIn() => SessionManager.isLoggedIn();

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
