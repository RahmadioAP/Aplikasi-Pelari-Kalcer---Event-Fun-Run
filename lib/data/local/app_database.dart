import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _database;

  Future<Database> get database async => _database ??= await _init();

  Future<Database> _init() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'pelari_kalcer.db'),
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            full_name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            password TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'runner',
            profile_image_path TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _ensureProfileImagePathColumn(db);
        }
      },
      onOpen: _ensureProfileImagePathColumn,
    );
  }

  Future<void> _ensureProfileImagePathColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(users)');
    if (!columns.any((column) => column['name'] == 'profile_image_path')) {
      await db.execute('ALTER TABLE users ADD COLUMN profile_image_path TEXT');
    }
  }
}
