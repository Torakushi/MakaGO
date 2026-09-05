import 'dart:convert';
import 'dart:io';

import 'package:makago/data/puzzle_repository.dart' show textHash;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> openFixtureDb({
  bool extraRanked = false,
  int extraPool = 0,
}) async {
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
      rank           INTEGER,
      root_marks     INTEGER NOT NULL DEFAULT 0,
      solvable       INTEGER NOT NULL DEFAULT 1,
      puzzle_type    TEXT,
      player_move_mode   TEXT,
      opponent_move_mode TEXT
    )''');

  for (final id in [19357, 91331, 100569, 102435]) {
    final doc =
        jsonDecode(File('test/fixtures/puzzle_$id.json').readAsStringSync())
            as Map<String, dynamic>;
    final puzzle = doc['puzzle'] as Map<String, dynamic>;
    final collection = doc['collection'] as Map<String, dynamic>;

    await db.insert('collections', {
      'id': collection['id'],
      'name': collection['name'],
      'puzzle_count': collection['puzzle_count'],
      'rating': (collection['rating'] as num).toDouble(),
      'rating_count': collection['rating_count'],
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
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
      'root_marks':
          ((puzzle['move_tree'] as Map<String, dynamic>)['marks'] as List?)
              ?.length ??
          0,
    });
  }

  // three plain one-move puzzles so the daily draw cannot drain the pool.
  // the domain tests expect exact ids, so these are opt in
  // extraPool adds more of the same around rank 15, for the tests that need a
  // whole session of ten
  final extras = [
    if (extraRanked) ...[(555010, 6), (555011, 11), (555012, 16)],
    for (var i = 0; i < extraPool; i++) (555100 + i, 14 + i % 3),
  ];
  for (final (id, rank) in extras) {
    await db.insert('puzzles', {
      'id': id,
      'collection_id': 10093,
      'name': 'Simple capture $rank',
      'width': 9,
      'height': 9,
      'initial_player': 'black',
      'description': null,
      'initial_state': jsonEncode({'black': 'cbdc', 'white': 'cc'}),
      'move_tree': jsonEncode({
        'x': -1,
        'y': -1,
        'branches': [
          {'x': 2, 'y': 3, 'correct_answer': true, 'text': 'Captured'},
        ],
      }),
      'rating': 4.0,
      'rating_count': 5,
      'rank': rank,
    });
  }

  // guided joseki, played by both colors on the shown moves only
  await db.insert('puzzles', {
    'id': 555003,
    'collection_id': 10093,
    'name': 'Tiny joseki',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': '', 'white': ''}),
    'move_tree': jsonEncode({
      'x': -1,
      'y': -1,
      'branches': [
        {
          'x': 2,
          'y': 2,
          'text': 'Take the corner',
          'branches': [
            {
              'x': 6,
              'y': 6,
              'text': 'White answers',
              'branches': [
                {'x': 6, 'y': 2, 'correct_answer': true, 'text': 'Joseki done'},
              ],
            },
          ],
        },
      ],
    }),
    'rating': 4.0,
    'rating_count': 5,
    'rank': 15,
    'puzzle_type': 'joseki',
    'player_move_mode': 'fixed',
    'opponent_move_mode': 'manual',
  });

  // the correct line ends on a white reply: the sandbox after a replay
  // must hand the turn back to black. rank null keeps it out of the pickers
  await db.insert('puzzles', {
    'id': 555005,
    'collection_id': 10093,
    'name': 'Ends on a white reply',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': 'cb', 'white': 'cc'}),
    'move_tree': jsonEncode({
      'x': -1,
      'y': -1,
      'branches': [
        {
          'x': 3,
          'y': 2,
          'branches': [
            {'x': 3, 'y': 3, 'correct_answer': true},
          ],
        },
        {'x': 1, 'y': 3, 'wrong_answer': true},
      ],
    }),
    'rating': 4.0,
    'rating_count': 5,
    'rank': null,
  });

  // one eye of each color: (0,0) is suicide for black, (8,8) for white.
  // rank null keeps it out of the pickers
  await db.insert('puzzles', {
    'id': 555006,
    'collection_id': 10093,
    'name': 'Two corner eyes',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': 'hiih', 'white': 'baab'}),
    'move_tree': jsonEncode({
      'x': -1,
      'y': -1,
      'branches': [
        {'x': 4, 'y': 4, 'correct_answer': true},
      ],
    }),
    'rating': 4.0,
    'rating_count': 5,
    'rank': null,
  });

  // no branch at all, like the real ones: candidates() must skip it
  await db.insert('puzzles', {
    'id': 555002,
    'collection_id': 10093,
    'name': 'Position with no solution',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': 'cb', 'white': 'cc'}),
    'move_tree': jsonEncode({'x': -1, 'y': -1}),
    'rating': 4.0,
    'rating_count': 5,
    'rank': 15,
    'solvable': 0,
  });

  // starts with marks on the board: candidates() must keep it out of ranked
  await db.insert('puzzles', {
    'id': 555001,
    'collection_id': 10093,
    'name': 'Which move? A or B',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': 'cb', 'white': 'cc'}),
    'move_tree': jsonEncode({
      'marks': [
        {
          'x': 3,
          'y': 2,
          'marks': {'letter': 'A'},
        },
        {
          'x': 5,
          'y': 2,
          'marks': {'letter': 'B'},
        },
      ],
      'branches': [
        {'x': 3, 'y': 2, 'correct_answer': true},
      ],
    }),
    'rating': 4.0,
    'rating_count': 5,
    'rank': 15,
    'root_marks': 2,
  });

  // rated and popular enough to reach the recommended row, no joseki inside
  await db.insert('collections', {
    'id': 10500,
    'name': 'Popular tesuji set',
    'puzzle_count': 1,
    'rating': 4.6,
    'rating_count': 60,
  });
  await db.insert('puzzles', {
    'id': 555004,
    'collection_id': 10500,
    'name': 'A tesuji',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': null,
    'initial_state': jsonEncode({'black': '', 'white': ''}),
    'move_tree': jsonEncode({
      'branches': [
        {'x': 3, 'y': 2, 'correct_answer': true},
      ],
    }),
    'rating': 4.0,
    'rating_count': 5,
    'rank': 15,
    'puzzle_type': 'tesuji',
    'player_move_mode': 'fixed',
  });

  await db.insert('collections', {
    'id': 900000001,
    'name': '[MakaGO] Capturing Stones',
    'puzzle_count': 1,
    'rating': 5.0,
    'rating_count': 1,
  });
  await db.insert('puzzles', {
    'id': 900001001,
    'collection_id': 900000001,
    'name': 'Capture in atari',
    'width': 9,
    'height': 9,
    'initial_player': 'black',
    'description': 'The white stone has one liberty left.',
    'initial_state': jsonEncode({'black': 'cbbccd', 'white': 'cc'}),
    'move_tree': jsonEncode({
      'branches': [
        {'x': 3, 'y': 2, 'correct_answer': true},
      ],
    }),
    'rating': 5.0,
    'rating_count': 1,
    'rank': 0,
  });

  // two more tutorials whose ids run the other way round from their ranks,
  // so the learn order cannot pass by sorting on the id
  for (final (collectionId, puzzleId, rank) in [
    (900000005, 900005001, 9),
    (900000009, 900009001, 3),
  ]) {
    await db.insert('collections', {
      'id': collectionId,
      'name': '[MakaGO] Lesson $collectionId',
      'puzzle_count': 1,
      'rating': 5.0,
      'rating_count': 1,
    });
    await db.insert('puzzles', {
      'id': puzzleId,
      'collection_id': collectionId,
      'name': 'Lesson $puzzleId',
      'width': 9,
      'height': 9,
      'initial_player': 'black',
      'description': null,
      'initial_state': jsonEncode({'black': 'cbbccd', 'white': 'cc'}),
      'move_tree': jsonEncode({
        'branches': [
          {'x': 3, 'y': 2, 'correct_answer': true},
        ],
      }),
      'rating': 5.0,
      'rating_count': 1,
      'rank': rank,
    });
  }

  // same schema as ogs-seed store.rs, keyed by hash of the cleaned text
  await db.execute('''
    CREATE TABLE translations (
      lang        TEXT NOT NULL,
      hash        TEXT NOT NULL,
      translation TEXT NOT NULL,
      PRIMARY KEY (lang, hash)
    )''');
  await db.insert('translations', {
    'lang': 'fr',
    'hash': textHash('The white stone has one liberty left.'),
    'translation': "La pierre blanche n'a plus qu'une liberté.",
  });
  await db.insert('translations', {
    'lang': 'fr',
    'hash': textHash('WRONG!'),
    'translation': 'FAUX !',
  });
  await db.insert('translations', {
    'lang': 'fr',
    'hash': textHash("Alex's Basic Shapes and Motion Collection"),
    'translation': "Formes de base et déplacements d'Alex",
  });
  return db;
}
