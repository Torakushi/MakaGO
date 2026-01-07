import 'dart:math';

class BoardMark {
  final Point<int> point;
  final String symbol;

  const BoardMark(this.point, this.symbol);

  bool get isLetter =>
      !const {'triangle', 'square', 'circle', 'cross'}.contains(symbol);
}

class MoveNode {
  final int x;
  final int y;
  final bool correctAnswer;
  final bool wrongAnswer;
  final String? text;
  final List<BoardMark> marks;
  final List<MoveNode> branches;

  const MoveNode({
    required this.x,
    required this.y,
    this.correctAnswer = false,
    this.wrongAnswer = false,
    this.text,
    this.marks = const [],
    this.branches = const [],
  });

  Point<int> get point => Point(x, y);

  factory MoveNode.fromJson(Map<String, dynamic> json) {
    final parentOf = <Map<String, dynamic>, Map<String, dynamic>?>{json: null};
    final childrenOf = <Map<String, dynamic>, List<MoveNode>>{};
    MoveNode? root;

    final stack = <(Map<String, dynamic>, bool)>[(json, false)];
    while (stack.isNotEmpty) {
      final (node, visited) = stack.removeLast();
      final raw = ((node['branches'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      if (!visited) {
        childrenOf[node] = [];
        stack.add((node, true));
        for (final child in raw.reversed) {
          parentOf[child] = node;
          stack.add((child, false));
        }
      } else {
        final built = _leaf(node, childrenOf.remove(node)!);
        final parent = parentOf[node];
        if (parent == null) {
          root = built;
        } else {
          childrenOf[parent]!.add(built);
        }
      }
    }
    return root!;
  }

  static MoveNode _leaf(Map<String, dynamic> json, List<MoveNode> branches) =>
      MoveNode(
        x: (json['x'] as num?)?.toInt() ?? -1,
        y: (json['y'] as num?)?.toInt() ?? -1,
        correctAnswer: json['correct_answer'] == true,
        wrongAnswer: json['wrong_answer'] == true,
        text: cleanText(json['text']),
        marks: _parseMarks(json['marks']),
        branches: branches,
      );

  static List<BoardMark> _parseMarks(Object? raw) {
    if (raw is! List) return const [];
    final out = <BoardMark>[];
    for (final entry in raw) {
      if (entry is! Map<String, dynamic>) continue;
      final x = (entry['x'] as num?)?.toInt();
      final y = (entry['y'] as num?)?.toInt();
      final marks = entry['marks'];
      if (x == null || y == null || x < 0 || y < 0) continue;
      if (marks is! Map<String, dynamic>) continue;
      final letter = marks['letter'] ?? marks['transient_letter'];
      if (letter is String && letter.trim().isNotEmpty) {
        out.add(BoardMark(Point(x, y), letter.trim()));
        continue;
      }
      for (final symbol in const ['triangle', 'square', 'circle', 'cross']) {
        if (marks[symbol] == true) {
          out.add(BoardMark(Point(x, y), symbol));
          break;
        }
      }
    }
    return out;
  }

  // OGS authors write html in move comments.
  // MUST match norm::clean in ogs-seed, the hash keys the translations. One
  // space of drift and nothing is found
  static String? cleanText(Object? raw) {
    if (raw is! String) return null;
    var t = raw.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    t = t.replaceAll(RegExp(r'<[^>]+>'), '');
    t = t
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .trim();
    return t.isEmpty ? null : t;
  }

  // iterative, trees pass 300 levels
  Set<String> allTexts() {
    final out = <String>{};
    final stack = [this];
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      final t = n.text;
      if (t != null) out.add(t);
      stack.addAll(n.branches);
    }
    return out;
  }

  MoveNode? childAt(Point<int> p) {
    for (final b in branches) {
      if (b.x == p.x && b.y == p.y) return b;
    }
    return null;
  }

  List<MoveNode> solutionLine() {
    final line = <MoveNode>[];
    var node = this;
    while (node.branches.isNotEmpty) {
      MoveNode? next;
      for (final b in node.branches) {
        if (!b.wrongAnswer && b._reachesCorrect()) {
          next = b;
          break;
        }
      }
      if (next == null) break;
      line.add(next);
      if (next.correctAnswer) break;
      node = next;
    }
    return line;
  }

  bool _reachesCorrect() {
    final stack = [this];
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      if (n.wrongAnswer) continue;
      if (n.correctAnswer) return true;
      stack.addAll(n.branches);
    }
    return false;
  }
}
