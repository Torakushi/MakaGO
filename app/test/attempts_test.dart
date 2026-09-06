import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';

void main() {
  sqfliteFfiInit();

  test('attempt rows carry mode, duration and hint', () async {
    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.recordAttempt(
      1,
      solved: true,
      mode: AttemptMode.training,
      durationMs: 1500,
      hintUsed: true,
    );
    await user.recordAttempt(
      1,
      solved: false,
      mode: AttemptMode.ranked,
      durationMs: 300,
    );

    final rows = await user.db.query('attempts', orderBy: 'id');
    expect(rows.length, 2);
    expect(rows.first['mode'], 'training');
    expect(rows.first['duration_ms'], 1500);
    expect(rows.first['hint_used'], 1);
    expect(rows.first['solved'], 1);
    expect(rows.last['mode'], 'ranked');
    expect(rows.last['solved'], 0);
    await user.db.close();
  });

  test('training and browse attempts dont count as ranked', () async {
    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.recordAttempt(7, solved: true, mode: AttemptMode.training);
    await user.recordAttempt(7, solved: true, mode: AttemptMode.browse);
    expect(await user.hasRankedAttempt(7), isFalse);

    await user.recordAttempt(7, solved: true, mode: AttemptMode.ranked);
    expect(await user.hasRankedAttempt(7), isTrue);
    await user.db.close();
  });

  test('stats reset wipes the journal and rating, keeps the gate', () async {
    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.setRating(15);
    await user.recordAttempt(9, solved: true, mode: AttemptMode.ranked);
    expect(await user.countsForRating(9), isFalse);
    await user.setStringSetting(UserRepository.kvDailyStreak, '4');
    await user.setStringSetting(UserRepository.kvDailyIds, '1,2,3');

    await user.resetStats();
    expect(await user.rating(), isNull);
    // the dailies restart too, a reset profile gets a fresh draw
    expect(await user.stringSetting(UserRepository.kvDailyStreak), isNull);
    expect(await user.stringSetting(UserRepository.kvDailyIds), isNull);
    expect((await user.db.query('attempts')).isEmpty, isTrue);
    expect(await user.countsForRating(9), isFalse);
    expect(await user.countsForRating(999), isTrue);

    await user.recordAttempt(10, solved: true, mode: AttemptMode.training);
    expect(await user.countsForRating(10), isTrue);
    await user.db.close();
  });

  test('v2 user db gains the rating_after column', () async {
    final dir = await Directory.systemTemp.createTemp('makago');
    final path = p.join(dir.path, 'user.db');
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE progress (puzzle_id INTEGER '
            'PRIMARY KEY, status TEXT NOT NULL, attempts INTEGER NOT NULL '
            'DEFAULT 0, last_seen_at INTEGER, solved_at INTEGER)',
          );
          await db.execute(
            'CREATE TABLE kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE attempts (id INTEGER PRIMARY KEY '
            'AUTOINCREMENT, puzzle_id INTEGER NOT NULL, at INTEGER NOT '
            'NULL, solved INTEGER NOT NULL, duration_ms INTEGER, '
            'hint_used INTEGER NOT NULL DEFAULT 0, mode TEXT NOT NULL)',
          );
        },
      ),
    );
    await old.insert('attempts', {
      'puzzle_id': 1,
      'at': 1000,
      'solved': 1,
      'mode': 'ranked',
    });
    await old.close();

    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: path,
    );
    await user.recordAttempt(
      2,
      solved: true,
      mode: AttemptMode.ranked,
      ratingAfter: 15.4,
    );
    final rows = await user.allAttempts();
    expect(rows.length, 2);
    expect(rows.first['rating_after'], isNull);
    expect(rows.last['rating_after'], 15.4);
    await user.db.close();
    await dir.delete(recursive: true);
  });

  test('favorite collections roundtrip', () async {
    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    expect(await user.favoriteCollections(), isEmpty);

    await user.setFavoriteCollection(1329, true);
    await user.setFavoriteCollection(279, true);
    expect(await user.favoriteCollections(), {1329, 279});

    await user.setFavoriteCollection(279, false);
    expect(await user.favoriteCollections(), {1329});
    await user.db.close();
  });

  test('v1 user db is migrated to v2 keeping progress', () async {
    final dir = await Directory.systemTemp.createTemp('makago');
    final path = p.join(dir.path, 'user.db');
    final old = await databaseFactoryFfi.openDatabase(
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
    await old.insert('progress', {
      'puzzle_id': 42,
      'status': 'solved',
      'attempts': 3,
    });
    await old.close();

    final user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: path,
    );
    expect((await user.progressOf(42))!.attempts, 3);

    await user.recordAttempt(42, solved: false, mode: AttemptMode.browse);
    expect((await user.db.query('attempts')).length, 1);
    await user.db.close();
    await dir.delete(recursive: true);
  });
}
