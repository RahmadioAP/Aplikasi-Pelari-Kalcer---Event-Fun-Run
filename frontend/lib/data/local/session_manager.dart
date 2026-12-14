import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionManager {
  static const _loggedIn = 'is_logged_in';
  static const _email = 'logged_in_email';
  static const _name = 'logged_in_name';
  static const _role = 'logged_in_role';
  static const _profileImagePath = 'logged_in_profile_image_path';
  static const _onboarded = 'onboarding_done';
  static const _remember = 'remember_me';
  static const _rememberEmail = 'remembered_email';
  static const _rememberPass = 'remembered_password';
  static const _accessToken = 'access_token';

  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  static Future<void> saveSession({
    required String email,
    required String name,
    required String role,
    String? accessToken,
    String? profileImagePath,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_loggedIn, true);
    await p.setString(_email, email);
    await p.setString(_name, name);
    await p.setString(_role, role);
    if (profileImagePath == null) {
      await p.remove(_profileImagePath);
    } else {
      await p.setString(_profileImagePath, profileImagePath);
    }
    if (accessToken != null) {
      await _secure.write(key: _accessToken, value: accessToken);
    }
  }

  static Future<String?> accessToken() => _secure.read(key: _accessToken);

  static Future<void> setRole(String role) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_role, role);
  }

  static Future<void> updateProfile({
    required String name,
    String? profileImagePath,
  }) async {
    final p = await SharedPreferences.getInstance();
    if (!await p.setString(_name, name)) {
      throw StateError('The profile name could not be saved.');
    }
    if (profileImagePath != null) {
      if (!await p.setString(_profileImagePath, profileImagePath)) {
        throw StateError('The profile photo could not be saved.');
      }
    }
  }

  static Future<bool> isLoggedIn() async {
    final p = await SharedPreferences.getInstance();
    return (p.getBool(_loggedIn) ?? false) && p.getString(_email) != null;
  }

  static Future<Map<String, String>?> currentUser() async {
    final p = await SharedPreferences.getInstance();
    if (!(p.getBool(_loggedIn) ?? false)) return null;
    final email = p.getString(_email);
    if (email == null) return null;
    final user = {
      'email': email,
      'name': p.getString(_name) ?? email,
      'role': p.getString(_role) ?? 'runner',
    };
    final profileImagePath = p.getString(_profileImagePath);
    if (profileImagePath != null) {
      user['profileImagePath'] = profileImagePath;
    }
    return user;
  }

  static Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_loggedIn, false);
    await p.remove(_email);
    await p.remove(_name);
    await p.remove(_role);
    await p.remove(_profileImagePath);
    await _secure.delete(key: _accessToken);
  }

  static Future<bool> hasSeenOnboarding() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_onboarded) ?? false;
  }

  static Future<void> setOnboardingSeen() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_onboarded, true);
  }

  static Future<void> saveRememberMe({
    required bool rememberMe,
    required String email,
    required String password,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_remember, rememberMe);
    if (rememberMe) {
      await _secure.write(key: _rememberEmail, value: email);
      await _secure.write(key: _rememberPass, value: password);
    } else {
      await _secure.delete(key: _rememberEmail);
      await _secure.delete(key: _rememberPass);
    }
  }

  static Future<Map<String, String>?> rememberedCredentials() async {
    final p = await SharedPreferences.getInstance();
    if (!(p.getBool(_remember) ?? false)) return null;
    final e = await _secure.read(key: _rememberEmail);
    final pw = await _secure.read(key: _rememberPass);
    if (e == null || pw == null) return null;
    return {'email': e, 'password': pw};
  }
}
