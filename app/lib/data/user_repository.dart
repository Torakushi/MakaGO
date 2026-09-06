import 'package:flutter/foundation.dart' show Uint8List;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

enum ProgressStatus { unseen, solved, failed }

enum AttemptMode { ranked, training, browse, learn }

class RatingSample {
  final double value;
  final int games;

  const RatingSample(this.value, this.games);
}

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
  static const settingShowMascot = 'show_mascot';
  static const settingHideNotes = 'hide_notes';
  static const settingLanguage = 'language';
  static const settingPuzzleLanguage = 'puzzle_language';
  static const settingThemeMode = 'theme_mode';
  static const settingGobanTheme = 'goban_theme';
  static const kvMakaIntroduced = 'maka_introduced';
  static const kvTapConfirmSeen = 'tap_confirm_seen';
  static const kvSpeedupOffered = 'speedup_offered';
  static const kvFreeSetup = 'free_setup';
  static const settingAnalysisDepth = 'analysis_depth';
  static const kvAnalysisBench = 'analysis_bench_ms';
  static const kvMakaRating = 'maka_rating';
  static const kvMakaGames = 'maka_games';
  static const kvFreeIntroSeen = 'free_intro_seen';
  static const kvDailyDate = 'daily_date';
  static const kvDailyIds = 'daily_ids';
  static const kvDailyState = 'daily_state';
  static const kvDailyStreak = 'daily_streak';
  static const kvDailyLastDone = 'daily_last_done';

  Database db;
  final DatabaseFactory? _factory;
  final String? _path;

  UserRepository(this.db, [this._factory, this._path]);

  static Future<UserRepository> open({
    DatabaseFactory? dbFactory,
    String? dbPath,
  }) async {
    final factory = dbFactory ?? databaseFactory;
    final path = dbPath ?? p.join(await factory.getDatabasesPath(), 'user.db');
    final db = await _openDb(factory, path);
    return UserRepository(db, factory, path);
  }

  static Future<Database> _openDb(DatabaseFactory factory, String path) {
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 6,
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
          await _createAttemptsTable(db);
          await _createCalibrationTables(db);
          await _createFavoritesTable(db);
          await _createHiddenTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createAttemptsTable(db);
          } else if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE attempts ADD COLUMN rating_after REAL',
            );
          }
          if (oldVersion < 4) await _createCalibrationTables(db);
          if (oldVersion < 5) await _createFavoritesTable(db);
          if (oldVersion < 6) await _createHiddenTable(db);
        },
      ),
    );
  }

  static Future<void> _createAttemptsTable(Database db) => db.execute('''
        CREATE TABLE attempts (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          puzzle_id   INTEGER NOT NULL,
          at          INTEGER NOT NULL,
          solved      INTEGER NOT NULL,
          duration_ms INTEGER,
          hint_used   INTEGER NOT NULL DEFAULT 0,
          mode        TEXT    NOT NULL,
          rating_after REAL
        )''');

  static Future<void> _createFavoritesTable(Database db) => db.execute('''
        CREATE TABLE favorite_collections (
          collection_id INTEGER PRIMARY KEY
        )''');

  static Future<void> _createHiddenTable(Database db) => db.execute('''
        CREATE TABLE hidden_puzzles (
          puzzle_id INTEGER PRIMARY KEY
        )''');

  static Future<void> _createCalibrationTables(Database db) async {
    await db.execute('''
        CREATE TABLE puzzle_ratings (
          puzzle_id INTEGER PRIMARY KEY,
          rating    REAL    NOT NULL,
          games     INTEGER NOT NULL DEFAULT 0
        )''');
    await db.execute('''
        CREATE TABLE collection_bias (
          collection_id INTEGER PRIMARY KEY,
          bias          REAL    NOT NULL,
          samples       INTEGER NOT NULL DEFAULT 0
        )''');
  }

  Future<double?> rating() async {
    final rows = await db.query('kv', where: 'key = ?', whereArgs: ['rating']);
    if (rows.isEmpty) return null;
    return double.parse(rows.single['value'] as String);
  }

  Future<void> setRating(double value) => db.insert('kv', {
    'key': 'rating',
    'value': value.toString(),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<bool> boolSetting(String key, {required bool fallback}) async {
    final rows = await db.query('kv', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return fallback;
    return rows.single['value'] == 'true';
  }

  Future<void> setBoolSetting(String key, bool value) => db.insert('kv', {
    'key': key,
    'value': '$value',
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<String?> stringSetting(String key) async {
    final rows = await db.query('kv', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.single['value'] as String;
  }

  // a screen can still be writing when the database closes under it, and
  // every kv row here is a cache that gets rebuilt
  Future<void> setStringSetting(String key, String value) async {
    if (!db.isOpen) return;
    await db.insert('kv', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<PuzzleProgress?> progressOf(int puzzleId) async {
    final rows = await db.query(
      'progress',
      where: 'puzzle_id = ?',
      whereArgs: [puzzleId],
    );
    return rows.isEmpty ? null : PuzzleProgress.fromRow(rows.single);
  }

  Future<Map<int, PuzzleProgress>> allProgress() async {
    final rows = await db.query('progress');
    return {
      for (final r in rows) r['puzzle_id'] as int: PuzzleProgress.fromRow(r),
    };
  }

  Future<void> recordAttempt(
    int puzzleId, {
    required bool solved,
    AttemptMode mode = AttemptMode.browse,
    int? durationMs,
    bool hintUsed = false,
    double? ratingAfter,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = await progressOf(puzzleId);
    final wasSolved = previous?.status == ProgressStatus.solved;
    await db.insert('progress', {
      'puzzle_id': puzzleId,
      'status': (solved || wasSolved)
          ? ProgressStatus.solved.name
          : ProgressStatus.failed.name,
      'attempts': (previous?.attempts ?? 0) + 1,
      'last_seen_at': now,
      'solved_at': solved && !wasSolved
          ? now
          : previous?.solvedAt?.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('attempts', {
      'puzzle_id': puzzleId,
      'at': now,
      'solved': solved ? 1 : 0,
      'duration_ms': durationMs,
      'hint_used': hintUsed ? 1 : 0,
      'mode': mode.name,
      'rating_after': ratingAfter,
    });
  }

  Future<List<Map<String, Object?>>> allAttempts() =>
      db.query('attempts', orderBy: 'at, id');

  Future<bool> hasRankedAttempt(int puzzleId) async {
    final rows = await db.query(
      'attempts',
      columns: ['id'],
      where: 'puzzle_id = ? AND mode = ?',
      whereArgs: [puzzleId, AttemptMode.ranked.name],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  // attempts but no journal: played before a stats reset, stays out of the
  // rating
  Future<bool> countsForRating(int puzzleId) async {
    if (await hasRankedAttempt(puzzleId)) return false;
    final previous = await progressOf(puzzleId);
    if (previous == null || previous.attempts == 0) return true;
    final rows = await db.query(
      'attempts',
      columns: ['id'],
      where: 'puzzle_id = ?',
      whereArgs: [puzzleId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> resetStats() async {
    await db.delete('attempts');
    // the dailies and their streak restart with the rating
    await db.delete(
      'kv',
      where: 'key IN (?, ?, ?, ?, ?, ?)',
      whereArgs: [
        'rating',
        kvDailyDate,
        kvDailyIds,
        kvDailyState,
        kvDailyStreak,
        kvDailyLastDone,
      ],
    );
  }

  Future<Map<int, RatingSample>> puzzleRatings() async {
    final rows = await db.query('puzzle_ratings');
    return {
      for (final r in rows)
        r['puzzle_id'] as int: RatingSample(
          (r['rating'] as num).toDouble(),
          r['games'] as int,
        ),
    };
  }

  Future<void> setPuzzleRating(int puzzleId, double rating, int games) =>
      db.insert('puzzle_ratings', {
        'puzzle_id': puzzleId,
        'rating': rating,
        'games': games,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Map<int, RatingSample>> collectionBiases() async {
    final rows = await db.query('collection_bias');
    return {
      for (final r in rows)
        r['collection_id'] as int: RatingSample(
          (r['bias'] as num).toDouble(),
          r['samples'] as int,
        ),
    };
  }

  Future<void> setCollectionBias(int collectionId, double bias, int samples) =>
      db.insert('collection_bias', {
        'collection_id': collectionId,
        'bias': bias,
        'samples': samples,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Set<int>> favoriteCollections() async {
    final rows = await db.query('favorite_collections');
    return rows.map((r) => r['collection_id'] as int).toSet();
  }

  Future<void> setFavoriteCollection(int collectionId, bool favorite) =>
      favorite
      ? db.insert('favorite_collections', {
          'collection_id': collectionId,
        }, conflictAlgorithm: ConflictAlgorithm.replace)
      : db.delete(
          'favorite_collections',
          where: 'collection_id = ?',
          whereArgs: [collectionId],
        );

  Future<Set<int>> hiddenPuzzles() async {
    final rows = await db.query('hidden_puzzles');
    return rows.map((r) => r['puzzle_id'] as int).toSet();
  }

  Future<void> setPuzzleHidden(int puzzleId, bool hidden) => hidden
      ? db.insert('hidden_puzzles', {
          'puzzle_id': puzzleId,
        }, conflictAlgorithm: ConflictAlgorithm.replace)
      : db.delete(
          'hidden_puzzles',
          where: 'puzzle_id = ?',
          whereArgs: [puzzleId],
        );

  Future<void> unhideAll() => db.delete('hidden_puzzles');

  Future<Uint8List> exportBytes() async {
    final (factory, path) = _backupTarget();
    await db.close();
    final bytes = await factory.readDatabaseBytes(path);
    db = await _openDb(factory, path);
    return bytes;
  }

  Future<void> importBytes(Uint8List bytes) async {
    final (factory, path) = _backupTarget();
    final checkPath = '$path.import_check';
    await factory.writeDatabaseBytes(checkPath, bytes);
    try {
      final check = await factory.openDatabase(
        checkPath,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final tables = await check.query(
        'sqlite_master',
        columns: ['name'],
        where: "type = 'table'",
      );
      final names = tables.map((r) => r['name']).toSet();
      await check.close();
      if (!names.contains('progress') || !names.contains('kv')) {
        throw const FormatException('not a MakaGO backup');
      }
    } finally {
      await factory.deleteDatabase(checkPath);
    }
    await db.close();
    await factory.writeDatabaseBytes(path, bytes);
    db = await _openDb(factory, path);
  }

  (DatabaseFactory, String) _backupTarget() {
    final factory = _factory;
    final path = _path;
    if (factory == null || path == null) {
      throw StateError('backup needs a repository created with open()');
    }
    return (factory, path);
  }
}
