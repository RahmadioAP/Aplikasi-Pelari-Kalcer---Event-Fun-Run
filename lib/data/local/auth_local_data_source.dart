import 'package:sqflite/sqflite.dart';

import '../model/user_model.dart';

class AuthLocalDataSource {
  final Database _db;
  AuthLocalDataSource(this._db);

  Future<void> insert(UserModel user) async {
    await _db.insert('users', user.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<UserModel?> byEmail(String email) async {
    final r = await _db.query('users', where: 'email = ?', whereArgs: [email], limit: 1);
    return r.isEmpty ? null : UserModel.fromMap(r.first);
  }
}
