import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/goban/board.dart';

import 'fixtures/test_db.dart';

void main() {
  late PuzzleRepository repo;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb());
  });

  test('lists the collections best rated first', () async {
    final collections = await repo.collections();
    expect(collections.length, 4);
    expect(collections.first.rating,
        greaterThanOrEqualTo(collections.last.rating));
  });

  test('tutorial collections are separate, in pedagogical order', () async {
    final collections = await repo.collections();
    expect(collections.any((c) => c.id >= tutorialCollectionsStart), isFalse);

    final tutorials = await repo.tutorialCollections();
    expect(tutorials.map((c) => c.id), [900000001]);
    expect(tutorials.first.name, contains('Capturing Stones'));
  });

  test('lists the puzzles of one collection', () async {
    final collections = await repo.collections();
    final withPuzzle =
        collections.firstWhere((c) => c.name.contains('2021vs'));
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
}
