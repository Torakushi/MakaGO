import 'dart:math';

import '../goban/board.dart';

enum FreeRules { chinese, japanese }

enum PlayRejection { occupied, suicide, ko }

class ScoreResult {
  final double black;
  final double white;
  final Map<Point<int>, Stone> territory;

  const ScoreResult(this.black, this.white, this.territory);

  double get margin => (black - white).abs();
  Stone? get winner =>
      black == white ? null : (black > white ? Stone.black : Stone.white);
}

class _Snapshot {
  final Board board;
  final Stone toPlay;
  final int blackPrisoners;
  final int whitePrisoners;
  final int passes;
  final String? addedSignature;

  const _Snapshot(
    this.board,
    this.toPlay,
    this.blackPrisoners,
    this.whitePrisoners,
    this.passes,
    this.addedSignature,
  );
}

class FreeGame {
  Board board;
  Stone toPlay = Stone.black;
  int blackPrisoners = 0;
  int whitePrisoners = 0;
  int passes = 0;

  final List<_Snapshot> _history = [];
  final Set<String> _seen = {};

  FreeGame(int size)
    : board = Board(width: size, height: size, stones: const {}) {
    _seen.add(_signature(board));
  }

  bool get over => passes >= 2;
  bool get canUndo => _history.isNotEmpty;
  int get moveNumber => _history.length;

  // positional superko, any earlier position is illegal again
  static String _signature(Board b) {
    final parts =
        b.stones.entries
            .map(
              (e) =>
                  '${e.key.x},${e.key.y}${e.value == Stone.black ? 'b' : 'w'}',
            )
            .toList()
          ..sort();
    return parts.join(';');
  }

  PlayRejection? tryPlay(Point<int> p) {
    if (over) return PlayRejection.occupied;
    if (board.stones.containsKey(p)) return PlayRejection.occupied;
    final next = board.place(p, toPlay);
    final (_, alive) = next.groupWithLiberty(p);
    if (!alive) return PlayRejection.suicide;
    final sig = _signature(next);
    if (_seen.contains(sig)) return PlayRejection.ko;

    final other = toPlay == Stone.black ? Stone.white : Stone.black;
    final captured =
        board.stones.values.where((s) => s == other).length -
        next.stones.values.where((s) => s == other).length;
    _history.add(
      _Snapshot(board, toPlay, blackPrisoners, whitePrisoners, passes, sig),
    );
    _seen.add(sig);
    if (toPlay == Stone.black) {
      blackPrisoners += captured;
    } else {
      whitePrisoners += captured;
    }
    board = next;
    toPlay = other;
    passes = 0;
    return null;
  }

  void pass() {
    if (over) return;
    _history.add(
      _Snapshot(board, toPlay, blackPrisoners, whitePrisoners, passes, null),
    );
    toPlay = toPlay == Stone.black ? Stone.white : Stone.black;
    passes += 1;
  }

  void undo() {
    if (_history.isEmpty) return;
    final s = _history.removeLast();
    if (s.addedSignature != null) _seen.remove(s.addedSignature);
    board = s.board;
    toPlay = s.toPlay;
    blackPrisoners = s.blackPrisoners;
    whitePrisoners = s.whitePrisoners;
    passes = s.passes;
  }

  // dead stones off, then regions bordered by one color. Chinese counts the
  // stones too, japanese the prisoners
  ScoreResult score({
    required Set<Point<int>> dead,
    required FreeRules rules,
    required double komi,
  }) {
    final stones = {...board.stones}..removeWhere((p, _) => dead.contains(p));
    final territory = <Point<int>, Stone>{};
    final visited = <Point<int>>{};

    for (var x = 0; x < board.width; x++) {
      for (var y = 0; y < board.height; y++) {
        final start = Point(x, y);
        if (stones.containsKey(start) || visited.contains(start)) continue;
        final region = <Point<int>>{start};
        final queue = [start];
        final borders = <Stone>{};
        while (queue.isNotEmpty) {
          final q = queue.removeLast();
          for (final n in _neighbors(q)) {
            final stone = stones[n];
            if (stone != null) {
              borders.add(stone);
            } else if (region.add(n)) {
              queue.add(n);
            }
          }
        }
        visited.addAll(region);
        if (borders.length == 1) {
          for (final p in region) {
            territory[p] = borders.single;
          }
        }
      }
    }

    var black = territory.values
        .where((s) => s == Stone.black)
        .length
        .toDouble();
    var white = territory.values
        .where((s) => s == Stone.white)
        .length
        .toDouble();
    if (rules == FreeRules.chinese) {
      black += stones.values.where((s) => s == Stone.black).length;
      white += stones.values.where((s) => s == Stone.white).length;
    } else {
      final deadBlack = dead
          .where((p) => board.stones[p] == Stone.black)
          .length;
      final deadWhite = dead
          .where((p) => board.stones[p] == Stone.white)
          .length;
      black += blackPrisoners + deadWhite;
      white += whitePrisoners + deadBlack;
    }
    return ScoreResult(black, white + komi, territory);
  }

  List<Point<int>> _neighbors(Point<int> p) =>
      [
            Point(p.x - 1, p.y),
            Point(p.x + 1, p.y),
            Point(p.x, p.y - 1),
            Point(p.x, p.y + 1),
          ]
          .where(
            (n) =>
                n.x >= 0 && n.x < board.width && n.y >= 0 && n.y < board.height,
          )
          .toList();
}
