import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/domain/free_play.dart';
import 'package:makago/goban/board.dart';

void main() {
  test('capture counts prisoners and removes the group', () {
    final game = FreeGame(5);
    // black surrounds the white stone at (1,0) in the corner
    expect(game.tryPlay(const Point(0, 0)), isNull); // b
    expect(game.tryPlay(const Point(1, 0)), isNull); // w
    expect(game.tryPlay(const Point(2, 0)), isNull); // b
    expect(game.tryPlay(const Point(4, 4)), isNull); // w elsewhere
    expect(game.tryPlay(const Point(1, 1)), isNull); // b captures
    expect(game.board.stones.containsKey(const Point(1, 0)), isFalse);
    expect(game.blackPrisoners, 1);
    expect(game.whitePrisoners, 0);
  });

  test('occupied and suicide are rejected', () {
    final game = FreeGame(5);
    game.tryPlay(const Point(1, 0)); // b
    expect(game.tryPlay(const Point(1, 0)), PlayRejection.occupied);
    game.tryPlay(const Point(4, 4)); // w
    game.tryPlay(const Point(0, 1)); // b
    game.tryPlay(const Point(3, 4)); // w
    game.tryPlay(const Point(1, 1)); // b: (0,0) is now a black eye
    expect(game.toPlay, Stone.white);
    expect(game.tryPlay(const Point(0, 0)), PlayRejection.suicide);
  });

  test('ko cannot be retaken immediately', () {
    final game = FreeGame(5);
    // classic ko shape around (1,1)/(2,1)
    game.tryPlay(const Point(1, 0)); // b
    game.tryPlay(const Point(2, 0)); // w
    game.tryPlay(const Point(0, 1)); // b
    game.tryPlay(const Point(3, 1)); // w
    game.tryPlay(const Point(1, 2)); // b
    game.tryPlay(const Point(2, 2)); // w
    game.tryPlay(const Point(2, 1)); // b takes the ko point
    expect(game.tryPlay(const Point(1, 1)), isNull); // w captures (2,1)
    expect(game.board.stones.containsKey(const Point(2, 1)), isFalse);
    // black may not recapture at once, the position would repeat
    expect(game.tryPlay(const Point(2, 1)), PlayRejection.ko);
    game.tryPlay(const Point(4, 4)); // b elsewhere
    game.tryPlay(const Point(4, 0)); // w answers
    expect(game.tryPlay(const Point(2, 1)), isNull); // now legal
  });

  test('two passes end the game, undo reopens it', () {
    final game = FreeGame(5);
    game.tryPlay(const Point(2, 2));
    game.pass();
    expect(game.over, isFalse);
    game.pass();
    expect(game.over, isTrue);
    expect(game.tryPlay(const Point(0, 0)), PlayRejection.occupied);
    game.undo();
    expect(game.over, isFalse);
    // the undone move is black's pass, black is back to play
    expect(game.toPlay, Stone.black);
  });

  test('undo restores board, prisoners and ko legality', () {
    final game = FreeGame(5);
    game.tryPlay(const Point(0, 0)); // b
    game.tryPlay(const Point(1, 0)); // w
    game.tryPlay(const Point(2, 0)); // b
    game.tryPlay(const Point(4, 4)); // w
    game.tryPlay(const Point(1, 1)); // b captures (1,0)
    expect(game.blackPrisoners, 1);
    game.undo();
    expect(game.blackPrisoners, 0);
    expect(game.board.stones[const Point(1, 0)], Stone.white);
    // the capture is legal again after the undo
    expect(game.tryPlay(const Point(1, 1)), isNull);
  });

  test('chinese vs japanese scoring differ on prisoners', () {
    // 5x5, black wall on x=2, black owns x<2 plus a capture, white owns x>2
    final game = FreeGame(5);
    game.tryPlay(const Point(2, 0)); // b
    game.tryPlay(const Point(3, 0)); // w
    game.tryPlay(const Point(2, 1)); // b
    game.tryPlay(const Point(3, 1)); // w
    game.tryPlay(const Point(2, 2)); // b
    game.tryPlay(const Point(3, 2)); // w
    game.tryPlay(const Point(2, 3)); // b
    game.tryPlay(const Point(3, 3)); // w
    game.tryPlay(const Point(2, 4)); // b
    game.tryPlay(const Point(3, 4)); // w
    game.tryPlay(const Point(0, 0)); // b
    game.tryPlay(const Point(1, 0)); // w invades
    game.tryPlay(const Point(1, 1)); // b
    game.tryPlay(const Point(4, 4)); // w fills own territory
    game.tryPlay(const Point(0, 1)); // b captures (1,0)
    expect(game.blackPrisoners, 1);

    // black: 7 territory left side, 8 stones; white: 4 territory, 6 stones
    final chinese = game.score(
      dead: const {},
      rules: FreeRules.chinese,
      komi: 7.5,
    );
    expect(chinese.black, 15);
    expect(chinese.white, 17.5);

    final japanese = game.score(
      dead: const {},
      rules: FreeRules.japanese,
      komi: 6.5,
    );
    expect(japanese.black, 7 + 1); // territory + prisoner
    expect(japanese.white, 4 + 6.5);
  });

  test('dead stones turn into territory and prisoners', () {
    final game = FreeGame(5);
    game.tryPlay(const Point(2, 0)); // b wall
    game.tryPlay(const Point(0, 0)); // w doomed invader
    game.tryPlay(const Point(2, 1)); // b
    game.pass(); // w
    game.tryPlay(const Point(2, 2)); // b
    game.pass(); // w
    game.tryPlay(const Point(2, 3)); // b
    game.pass(); // w
    game.tryPlay(const Point(2, 4)); // b

    final dead = {const Point(0, 0)};
    final japanese = game.score(dead: dead, rules: FreeRules.japanese, komi: 0);
    // no living white stone left: the whole board is black territory
    expect(japanese.black, 20 + 1); // territory + dead prisoner
    expect(japanese.territory[const Point(0, 0)], Stone.black);

    final chinese = game.score(dead: dead, rules: FreeRules.chinese, komi: 0);
    expect(chinese.black, 20 + 5); // territory + wall stones
  });
}
