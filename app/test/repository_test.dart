import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:makago/data/models.dart';
import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/goban/board.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/test_db.dart';

void main() {
  late PuzzleRepository repo;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb());
  });

  test('lists the collections best rated first', () async {
    final collections = await repo.collections();
    expect(collections.length, 5);
    expect(
      collections.first.rating,
      greaterThanOrEqualTo(collections.last.rating),
    );
  });

  test('tutorial collections are separate, in pedagogical order', () async {
    final collections = await repo.collections();
    expect(collections.any((c) => c.id >= tutorialCollectionsStart), isFalse);

    // easiest first, whatever the ids say
    final tutorials = await repo.tutorialCollections();
    expect(tutorials.map((c) => c.id), [900000001, 900000009, 900000005]);
    expect(tutorials.first.name, contains('Capturing Stones'));
  });

  test('lists the puzzles of one collection', () async {
    final collections = await repo.collections();
    final withPuzzle = collections.firstWhere((c) => c.name.contains('2021vs'));
    final puzzles = await repo.puzzlesOf(withPuzzle.id);
    expect(puzzles.map((p) => p.id), contains(19357));
  });

  test('average ranks and solved counts per collection', () async {
    final avg = await repo.collectionAvgRanks();
    expect(avg[900000001], 0);

    final collections = await repo.collections();
    final ogs = collections.firstWhere((c) => c.name.contains('2021vs'));
    final counts = await repo.solvedCounts({19357, 900001001});
    expect(counts[ogs.id], 1);
    expect(counts[900000001], 1);
    expect(await repo.solvedCounts({}), isEmpty);
  });

  test('loads a full puzzle ready for the engine', () async {
    final puzzle = await repo.puzzle(19357);
    expect(puzzle.toPlay, Stone.white);
    expect(puzzle.board.stones[const Point(0, 2)], Stone.black);
    expect(puzzle.root.branches.length, 3);
    expect(puzzle.rank, 0);
  });

  test(
    'marked, unsolvable and fixed-mode puzzles never reach ranked',
    () async {
      final picks = await repo.candidates(1, 38);
      final ids = picks.map((p) => p.id);
      expect(ids, contains(91331));
      expect(ids, isNot(contains(555001)));
      expect(ids, isNot(contains(555002)));
      expect(ids, isNot(contains(555003)));
    },
  );

  test('the move modes reach the puzzle model', () async {
    final guided = await repo.puzzle(555003);
    expect(guided.fixedMoves, isTrue);
    expect(guided.manualOpponent, isTrue);

    final normal = await repo.puzzle(19357);
    expect(normal.fixedMoves, isFalse);
    expect(normal.manualOpponent, isFalse);
  });

  test(
    'the puzzle type filter narrows collections and their puzzles',
    () async {
      expect(await repo.puzzleTypes(), contains('joseki'));

      final withJoseki = await repo.collectionsWithType('joseki');
      expect(withJoseki, contains(10093));

      final all = await repo.puzzlesOf(10093);
      final joseki = await repo.puzzlesOf(10093, type: 'joseki');
      expect(joseki.map((p) => p.id), [555003]);
      expect(all.length, greaterThan(joseki.length));
    },
  );

  test(
    'translations come back keyed by source text, misses fall out',
    () async {
      expect(await repo.translationLanguages(), {'fr'});

      final map = await repo.translationsFor('fr', {
        'The white stone has one liberty left.',
        'WRONG!',
        'never translated',
      });
      expect(map, {
        'The white stone has one liberty left.':
            "La pierre blanche n'a plus qu'une liberté.",
        'WRONG!': 'FAUX !',
      });

      expect(await repo.translationsFor('ja', {'WRONG!'}), isEmpty);
      expect(await repo.translationsFor('fr', {}), isEmpty);
    },
  );

  test('a zlib move_tree loads like a plain one', () async {
    final plain = await repo.puzzle(19357);
    final row = Map.of(
      (await repo.db.query(
        'puzzles',
        where: 'id = ?',
        whereArgs: [19357],
      )).single,
    );
    row['move_tree'] = Uint8List.fromList(
      const ZLibEncoder().encode(utf8.encode(row['move_tree'] as String)),
    );

    final fromBlob = Puzzle.fromRow(row);
    expect(fromBlob.root.branches.length, plain.root.branches.length);
    expect(fromBlob.board.stones, plain.board.stones);
    expect(fromBlob.description, plain.description);
  });

  test(
    'a db without a translations table means english, not an error',
    () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      final bare = PuzzleRepository(db);
      expect(await bare.translationLanguages(), isEmpty);
      expect(await bare.translationsFor('fr', {'WRONG!'}), isEmpty);
      await db.close();
    },
  );
}
