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

  test('lists the puzzles of one collection', () async {
    final collections = await repo.collections();
    final withPuzzle =
        collections.firstWhere((c) => c.name.contains('2021vs'));
    final puzzles = await repo.puzzlesOf(withPuzzle.id);
    expect(puzzles.map((p) => p.id), contains(19357));
  });

  test('loads a full puzzle ready for the engine', () async {
    final puzzle = await repo.puzzle(19357);
    expect(puzzle.toPlay, Stone.white);
    expect(puzzle.board.stones[const Point(0, 2)], Stone.black);
    expect(puzzle.root.branches.length, 3);
    expect(puzzle.rank, 0);
  });
}
