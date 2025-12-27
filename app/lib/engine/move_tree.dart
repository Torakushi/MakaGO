import 'dart:math';

class MoveNode {
  final int x;
  final int y;
  final bool correctAnswer;
  final bool wrongAnswer;
  final String? text;
  final List<MoveNode> branches;

  const MoveNode({
    required this.x,
    required this.y,
    this.correctAnswer = false,
    this.wrongAnswer = false,
    this.text,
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
        text: (json['text'] as String?)?.trim().isEmpty ?? true
            ? null
            : (json['text'] as String).trim(),
        branches: branches,
      );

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
