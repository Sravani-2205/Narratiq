import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/book.dart';

class StorageService {
  static Database? _db;

  static Future<void> init() async {
    _db = await openDatabase(
      join(await getDatabasesPath(), 'narratiq.db'),
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE books (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            author TEXT NOT NULL,
            filePath TEXT NOT NULL,
            coverPath TEXT,
            lastReadPosition INTEGER DEFAULT 0,
            scrollOffset REAL DEFAULT 0.0,
            dateAdded TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE books ADD COLUMN scrollOffset REAL DEFAULT 0.0',
          );
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        }
      },
    );
  }

  // ── Books ─────────────────────────────────────────────────────────────────

  static Future<void> saveBook(Book book) async {
    await _db!.insert(
      'books',
      book.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Book>> getAllBooks() async {
    final maps = await _db!.query('books', orderBy: 'dateAdded DESC');
    return maps.map((m) => Book.fromMap(m)).toList();
  }

  static Future<void> deleteBook(String id) async {
    await _db!.delete('books', where: 'id = ?', whereArgs: [id]);
  }

  static Future<Book?> getBook(String id) async {
    final maps = await _db!.query('books', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Book.fromMap(maps.first);
  }

  static Future<void> updateChapterIndex(
      String bookId, int chapterIndex) async {
    await _db!.update(
      'books',
      {'lastReadPosition': chapterIndex},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  static Future<void> updateScrollOffset(
      String bookId, double offset) async {
    await _db!.update(
      'books',
      {'scrollOffset': offset},
      where: 'id = ?',
      whereArgs: [bookId],
    );
  }

  // ── Settings ──────────────────────────────────────────────────────────────

  static Future<void> setSetting(String key, String value) async {
    await _db!.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<String?> getSetting(String key) async {
    final maps = await _db!.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    if (maps.isEmpty) return null;
    return maps.first['value'] as String?;
  }
}