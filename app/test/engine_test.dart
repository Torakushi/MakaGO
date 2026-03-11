import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/engine/move_tree.dart';
import 'package:makago/engine/puzzle_engine.dart';
import 'package:makago/goban/board.dart';

PuzzleEngine engineFromFixture(String name, {int seed = 1}) {
  final json =
      jsonDecode(File('test/fixtures/$name').readAsStringSync())
          as Map<String, dynamic>;
  final puzzle = json['puzzle'] as Map<String, dynamic>;
  final state = puzzle['initial_state'] as Map<String, dynamic>;
  return PuzzleEngine(
    root: MoveNode.fromJson(puzzle['move_tree'] as Map<String, dynamic>),
    board: Board.fromOgs(
      width: (puzzle['width'] as num).toInt(),
      height: (puzzle['height'] as num).toInt(),
      black: (state['black'] as String?) ?? '',
      white: (state['white'] as String?) ?? '',
    ),
    playerColor:
        puzzle['initial_player'] == 'white' ? Stone.white : Stone.black,
    rng: Random(seed),
  );
}

void main() {
  group('board capture', () {
    test('a stone with no liberty left is removed', () {
      var board = Board.fromOgs(width: 9, height: 9, black: 'ba', white: 'aa');
      board = board.place(const Point(0, 1), Stone.black);
      expect(board.stones.containsKey(const Point(0, 0)), isFalse);
      expect(board.stones[const Point(0, 1)], Stone.black);
    });
  });

  group('puzzle 19357 (flat: 1 correct, 2 wrong)', () {
    test('correct first move solves', () {
      final e = engineFromFixture('puzzle_19357.json');
      final r = e.play(const Point(0, 0));
      expect(r.outcome, PlayOutcome.solved);
      expect(e.finished, isTrue);
    });

    test('wrong branch fails', () {
      final e = engineFromFixture('puzzle_19357.json');
      final r = e.play(const Point(0, 1));
      expect(r.outcome, PlayOutcome.wrong);
    });

    test('a move outside the tree fails', () {
      final e = engineFromFixture('puzzle_19357.json');
      final r = e.play(const Point(10, 10));
      expect(r.outcome, PlayOutcome.wrong);
      expect(r.replies, isEmpty);
    });

    test('solution from start is the correct move', () {
      final e = engineFromFixture('puzzle_19357.json');
      expect(e.solution(), [(const Point(0, 0), Stone.white)]);
    });
  });

  group('puzzle 102435 (sequence with opponent reply)', () {
    test('good move advances, opponent answers, then solved', () {
      final e = engineFromFixture('puzzle_102435.json');

      final r1 = e.play(const Point(4, 18));
      expect(r1.outcome, PlayOutcome.advanced);
      expect(r1.replies, [(const Point(3, 18), Stone.black)]);
      expect(e.board.stones[const Point(3, 18)], Stone.black);

      final r2 = e.play(const Point(3, 17));
      expect(r2.outcome, PlayOutcome.solved);
    });

    test('playing on an occupied point is refused', () {
      final e = engineFromFixture('puzzle_102435.json');
      e.play(const Point(4, 18));
      final r = e.play(const Point(3, 18));
      expect(r.outcome, PlayOutcome.wrong);
    });
  });

  group('puzzle 91331 (96 levels deep)', () {
    test('parses without recursion issues', () {
      final e = engineFromFixture('puzzle_91331.json');
      expect(e.root.branches, isNotEmpty);
    });

    test('author comments travel with the moves', () {
      final e = engineFromFixture('puzzle_91331.json');
      final first = e.root.branches.first;
      final r = e.play(first.point);
      expect(r.notes, isNotEmpty);
    });

    test('the solution line ends on a correct answer', () {
      final e = engineFromFixture('puzzle_91331.json');
      final line = e.root.solutionLine();
      expect(line, isNotEmpty);
      expect(line.last.correctAnswer, isTrue);
    });
  });

  group('undo', () {
    test('a wrong move can be taken back and the line continued', () {
      final e = engineFromFixture('puzzle_19357.json');
      final good = e.root.solutionLine().first;
      final board0 = e.board;

      final bad = const Point(8, 8);
      expect(e.play(bad).outcome, PlayOutcome.wrong);
      expect(e.finished, isTrue);

      e.undo();
      expect(e.finished, isFalse);
      expect(e.board.stones, board0.stones);
      expect(e.play(good.point).outcome, isNot(PlayOutcome.wrong));
    });

    test('undo on a fresh puzzle does nothing', () {
      final e = engineFromFixture('puzzle_19357.json');
      expect(e.canUndo, isFalse);
      expect(e.undo(), isNull);
      expect(e.board.stones, isNotEmpty);
    });
  });

  group('guided mode', () {
    PuzzleEngine guided() => PuzzleEngine(
          root: MoveNode.fromJson({
            'x': -1,
            'y': -1,
            'branches': [
              {
                'x': 2, 'y': 2,
                'branches': [
                  {
                    'x': 6, 'y': 6,
                    'branches': [
                      {'x': 6, 'y': 2, 'correct_answer': true},
                    ],
                  },
                ],
              },
            ],
          }),
          board: Board.fromOgs(width: 9, height: 9, black: '', white: ''),
          playerColor: Stone.black,
          autoReply: false,
        );

    test('the player plays both colors, one tree step per tap', () {
      final e = guided();
      expect(e.nextMoves, [const Point(2, 2)]);
      expect(e.toPlay, Stone.black);

      expect(e.play(const Point(2, 2)).outcome, PlayOutcome.advanced);
      expect(e.board.stones[const Point(2, 2)], Stone.black);
      expect(e.toPlay, Stone.white);
      expect(e.nextMoves, [const Point(6, 6)]);

      expect(e.play(const Point(6, 6)).outcome, PlayOutcome.advanced);
      expect(e.board.stones[const Point(6, 6)], Stone.white);

      expect(e.play(const Point(6, 2)).outcome, PlayOutcome.solved);
      expect(e.board.stones[const Point(6, 2)], Stone.black);
    });

    test('off tree still fails, the screen blocks it before the engine', () {
      final e = guided();
      expect(e.play(const Point(8, 8)).outcome, PlayOutcome.wrong);
    });
  });
}
