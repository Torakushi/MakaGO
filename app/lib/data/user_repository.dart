import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

enum ProgressStatus { unseen, solved, failed }

class PuzzleProgress {
  final int puzzleId;
  final ProgressStatus status;
  final int attempts;
  final DateTime? lastSeenAt;
  final DateTime? solvedAt;

  const PuzzleProgress({
    required this.puzzleId,
    required this.status,
    required this.attempts,
    this.lastSeenAt,
    this.solvedAt,
  });

  factory PuzzleProgress.fromRow(Map<String, Object?> row) => PuzzleProgress(
        puzzleId: row['puzzle_id'] as int,
        status: ProgressStatus.values.byName(row['status'] as String),
        attempts: row['attempts'] as int,
        lastSeenAt: _date(row['last_seen_at']),
        solvedAt: _date(row['solved_at']),
      );

  static DateTime? _date(Object? millis) => millis == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(millis as int);
}

class UserRepository {
  static const settingAutoNext = 'auto_next';
  static const settingTapDirect = 'tap_direct';
  static const settingSpacedRepetition = 'spaced_repetition';

  final Database db;

  UserRepository(this.db);

  static Future<UserRepository> open(
      {DatabaseFactory? dbFactory, String? dbPath}) async {
    final factory =
        dbFactory ?? (kIsWeb ? databaseFactoryFfiWeb : databaseFactory);
    final path = dbPath ??
        (kIsWeb
            ? 'user.db'
            : p.join(await factory.getDatabasesPath(), 'user.db'));
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE progress (
              puzzle_id    INTEGER PRIMARY KEY,
              status       TEXT    NOT NULL,
              attempts     INTEGER NOT NULL DEFAULT 0,
              last_seen_at INTEGER,
              solved_at    INTEGER
            )''');
          await db.execute('''
            CREATE TABLE kv (
              key   TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )''');
        },
      ),
    );
    return UserRepository(db);
  }


  Future<double?> rating() async {
    final rows =
        await db.query('kv', where: 'key = ?', whereArgs: ['rating']);
    if (rows.isEmpty) return null;
    return double.parse(rows.single['value'] as String);
  }

  Future<void> setRating(double value) => db.insert(
        'kv',
        {'key': 'rating', 'value': value.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );


  Future<bool> boolSetting(String key, {required bool fallback}) async {
    final rows = await db.query('kv', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return fallback;
    return rows.single['value'] == 'true';
  }

  Future<void> setBoolSetting(String key, bool value) => db.insert(
        'kv',
        {'key': key, 'value': '$value'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<PuzzleProgress?> progressOf(int puzzleId) async {
    final rows = await db
        .query('progress', where: 'puzzle_id = ?', whereArgs: [puzzleId]);
    return rows.isEmpty ? null : PuzzleProgress.fromRow(rows.single);
  }

  Future<Map<int, PuzzleProgress>> allProgress() async {
    final rows = await db.query('progress');
    return {
      for (final r in rows) r['puzzle_id'] as int: PuzzleProgress.fromRow(r)
    };
  }

  Future<void> recordAttempt(int puzzleId, {required bool solved}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = await progressOf(puzzleId);
    final wasSolved = previous?.status == ProgressStatus.solved;
    await db.insert(
      'progress',
      {
        'puzzle_id': puzzleId,
        'status': (solved || wasSolved)
            ? ProgressStatus.solved.name
            : ProgressStatus.failed.name,
        'attempts': (previous?.attempts ?? 0) + 1,
        'last_seen_at': now,
        'solved_at': solved && !wasSolved
            ? now
            : previous?.solvedAt?.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
