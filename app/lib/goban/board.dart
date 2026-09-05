import 'dart:math';

enum Stone { black, white }

class Board {
  final int width;
  final int height;
  final Map<Point<int>, Stone> stones;

  const Board({
    required this.width,
    required this.height,
    required this.stones,
  });

  factory Board.fromOgs({
    required int width,
    required int height,
    required String black,
    required String white,
  }) {
    final stones = <Point<int>, Stone>{};
    for (final p in _parseSgfCoords(black)) {
      stones[p] = Stone.black;
    }
    for (final p in _parseSgfCoords(white)) {
      stones[p] = Stone.white;
    }
    return Board(width: width, height: height, stones: stones);
  }

  Board copyWith({Map<Point<int>, Stone>? stones}) =>
      Board(width: width, height: height, stones: stones ?? this.stones);

  bool _inside(Point<int> p) =>
      p.x >= 0 && p.x < width && p.y >= 0 && p.y < height;

  List<Point<int>> _neighbors(Point<int> p) => [
    Point(p.x - 1, p.y),
    Point(p.x + 1, p.y),
    Point(p.x, p.y - 1),
    Point(p.x, p.y + 1),
  ].where(_inside).toList();

  (Set<Point<int>>, bool) _group(Point<int> p, Map<Point<int>, Stone> stones) {
    final color = stones[p]!;
    final group = <Point<int>>{p};
    final queue = [p];
    var hasLiberty = false;
    while (queue.isNotEmpty) {
      for (final n in _neighbors(queue.removeLast())) {
        if (!stones.containsKey(n)) {
          hasLiberty = true;
        } else if (stones[n] == color && group.add(n)) {
          queue.add(n);
        }
      }
    }
    return (group, hasLiberty);
  }

  (Set<Point<int>>, bool) groupWithLiberty(Point<int> p) => _group(p, stones);

  Board place(Point<int> p, Stone color) {
    final next = {...stones, p: color};
    final other = color == Stone.black ? Stone.white : Stone.black;
    for (final n in _neighbors(p)) {
      if (next[n] == other) {
        final (group, alive) = _group(n, next);
        if (!alive) next.removeWhere((k, _) => group.contains(k));
      }
    }
    return copyWith(stones: next);
  }

  // captures apply first, a capturing move is never suicide
  bool isSuicide(Point<int> p, Stone color) {
    final next = place(p, color);
    final (_, alive) = next.groupWithLiberty(p);
    return !alive;
  }

  ({int left, int top, int right, int bottom}) regionOfInterest({
    int margin = 2,
  }) {
    if (stones.isEmpty) {
      return (left: 0, top: 0, right: width - 1, bottom: height - 1);
    }
    var minX = width, minY = height, maxX = 0, maxY = 0;
    for (final p in stones.keys) {
      minX = min(minX, p.x);
      minY = min(minY, p.y);
      maxX = max(maxX, p.x);
      maxY = max(maxY, p.y);
    }
    var left = minX - margin;
    var top = minY - margin;
    var right = maxX + margin;
    var bottom = maxY + margin;
    if (left <= 1) left = 0;
    if (top <= 1) top = 0;
    if (right >= width - 2) right = width - 1;
    if (bottom >= height - 2) bottom = height - 1;
    return (
      left: left.clamp(0, width - 1),
      top: top.clamp(0, height - 1),
      right: right.clamp(0, width - 1),
      bottom: bottom.clamp(0, height - 1),
    );
  }

  List<Point<int>> get hoshi {
    if (width != height) return const [];
    switch (width) {
      case 19:
        return const [
          3,
          9,
          15,
        ].expand((x) => [3, 9, 15].map((y) => Point(x, y))).toList();
      case 13:
        return const [
          Point(3, 3),
          Point(9, 3),
          Point(6, 6),
          Point(3, 9),
          Point(9, 9),
        ];
      case 9:
        return const [
          Point(2, 2),
          Point(6, 2),
          Point(4, 4),
          Point(2, 6),
          Point(6, 6),
        ];
      default:
        return const [];
    }
  }

  static Iterable<Point<int>> _parseSgfCoords(String s) sync* {
    for (var i = 0; i + 1 < s.length; i += 2) {
      yield Point(s.codeUnitAt(i) - 0x61, s.codeUnitAt(i + 1) - 0x61);
    }
  }
}
