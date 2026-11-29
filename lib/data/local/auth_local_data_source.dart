import 'package:sqflite/sqflite.dart';

import '../model/user_model.dart';

class AuthLocalDataSource {
  final Database _db;
  AuthLocalDataSource(this._db);

  Future<void> insert(UserModel user) async {
    await _db.insert(
      'users',
      user.toMap()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<UserModel?> byEmail(String email) async {
    final r = await _db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );
    return r.isEmpty ? null : UserModel.fromMap(r.first);
  }

  Future<void> updateProfile({
    required String email,
    required String name,
    String? profileImagePath,
  }) async {
    final values = <String, Object?>{'full_name': name};
    if (profileImagePath != null) {
      values['profile_image_path'] = profileImagePath;
    }
    final updated = await _db.update(
      'users',
      values,
      where: 'email = ?',
      whereArgs: [email],
    );
    if (updated == 0) {
      throw StateError('The account profile could not be found.');
    }
  }
}
