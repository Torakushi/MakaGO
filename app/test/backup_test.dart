import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late UserRepository user;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('makago');
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: p.join(dir.path, 'user.db'),
    );
  });

  tearDown(() async {
    await user.db.close();
    await dir.delete(recursive: true);
  });

  test('export then import restores everything', () async {
    await user.setRating(22);
    await user.recordAttempt(
      1,
      solved: true,
      mode: AttemptMode.ranked,
      ratingAfter: 22.3,
    );
    await user.setPuzzleRating(1, 17.5, 1);
    final backup = await user.exportBytes();

    await user.resetStats();
    await user.setRating(5);
    expect(await user.rating(), 5);
    expect(await user.allAttempts(), isEmpty);

    await user.importBytes(backup);
    expect(await user.rating(), 22);
    expect((await user.allAttempts()).length, 1);
    expect((await user.puzzleRatings())[1]!.value, 17.5);

    await user.setRating(23);
    expect(await user.rating(), 23);
  });

  test('garbage import is rejected and nothing is lost', () async {
    await user.setRating(22);
    await expectLater(
      user.importBytes(Uint8List.fromList(List.filled(64, 42))),
      throwsA(anything),
    );
    expect(await user.rating(), 22);
  });

  test('a v1 backup is migrated on import', () async {
    final oldPath = p.join(dir.path, 'old.db');
    final old = await databaseFactoryFfi.openDatabase(
      oldPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE progress (puzzle_id INTEGER '
            'PRIMARY KEY, status TEXT NOT NULL, attempts INTEGER NOT NULL '
            'DEFAULT 0, last_seen_at INTEGER, solved_at INTEGER)',
          );
          await db.execute(
            'CREATE TABLE kv (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
        },
      ),
    );
    await old.insert('kv', {'key': 'rating', 'value': '12.0'});
    await old.close();
    final bytes = await databaseFactoryFfi.readDatabaseBytes(oldPath);

    await user.importBytes(bytes);
    expect(await user.rating(), 12);
    await user.recordAttempt(3, solved: true, mode: AttemptMode.ranked);
    expect((await user.allAttempts()).length, 1);
  });
}
