import 'dart:convert';
import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> openFixtureDb() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await db.execute('''
    CREATE TABLE collections (
      id            INTEGER PRIMARY KEY,
      name          TEXT    NOT NULL,
      puzzle_count  INTEGER NOT NULL,
      rating        REAL    NOT NULL,
      rating_count  INTEGER NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE puzzles (
      id             INTEGER PRIMARY KEY,
      collection_id  INTEGER NOT NULL,
      name           TEXT    NOT NULL,
      width          INTEGER NOT NULL,
      height         INTEGER NOT NULL,
      initial_player TEXT    NOT NULL,
      description    TEXT,
      initial_state  TEXT    NOT NULL,
      move_tree      TEXT    NOT NULL,
      rating         REAL    NOT NULL,
      rating_count   INTEGER NOT NULL,
      rank           INTEGER
    )''');

  for (final id in [19357, 91331, 100569, 102435]) {
    final doc = jsonDecode(
            File('test/fixtures/puzzle_$id.json').readAsStringSync())
        as Map<String, dynamic>;
    final puzzle = doc['puzzle'] as Map<String, dynamic>;
    final collection = doc['collection'] as Map<String, dynamic>;

    await db.insert(
      'collections',
      {
        'id': collection['id'],
        'name': collection['name'],
        'puzzle_count': collection['puzzle_count'],
        'rating': (collection['rating'] as num).toDouble(),
        'rating_count': collection['rating_count'],
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    await db.insert('puzzles', {
      'id': doc['id'],
      'collection_id': collection['id'],
      'name': doc['name'],
      'width': puzzle['width'],
      'height': puzzle['height'],
      'initial_player': puzzle['initial_player'],
      'description': puzzle['puzzle_description'],
      'initial_state': jsonEncode(puzzle['initial_state']),
      'move_tree': jsonEncode(puzzle['move_tree']),
      'rating': ((doc['rating'] ?? 0) as num).toDouble(),
      'rating_count': doc['rating_count'] ?? 0,
      'rank': puzzle['puzzle_rank'],
    });
  }
  return db;
}
