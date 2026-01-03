import 'dart:math';

import '../goban/board.dart';
import 'move_tree.dart';

enum PlayOutcome {
  advanced,

  solved,

  wrong,
}

class PlayResult {
  final PlayOutcome outcome;

  final List<(Point<int>, Stone)> replies;

  final List<String> notes;

  const PlayResult(this.outcome, [this.replies = const [], this.notes = const []]);
}

class PuzzleEngine {
  final MoveNode root;
  final Stone playerColor;
  final Random _rng;

  Board board;
  MoveNode _cursor;
  bool _finished = false;

  PuzzleEngine({
    required this.root,
    required this.board,
    required this.playerColor,
    Random? rng,
  })  : _cursor = root,
        _rng = rng ?? Random();

  Stone get opponentColor =>
      playerColor == Stone.black ? Stone.white : Stone.black;

  bool get finished => _finished;

  List<BoardMark> get marks => _cursor.marks;

  PlayResult play(Point<int> p) {
    if (_finished || board.stones.containsKey(p)) {
      return const PlayResult(PlayOutcome.wrong);
    }
    final node = _cursor.childAt(p);

    if (node == null) {
      board = board.place(p, playerColor);
      _finished = true;
      return const PlayResult(PlayOutcome.wrong);
    }

    board = board.place(p, playerColor);
    _cursor = node;
    final notes = [if (node.text != null) node.text!];

    if (node.correctAnswer) {
      _finished = true;
      return PlayResult(PlayOutcome.solved, const [], notes);
    }

    if (node.wrongAnswer) {
      final replies = _playLine(node, opponentColor, notes);
      _finished = true;
      return PlayResult(PlayOutcome.wrong, replies, notes);
    }

    if (node.branches.isEmpty) {
      _finished = true;
      return PlayResult(PlayOutcome.solved, const [], notes);
    }
    final reply = node.branches[_rng.nextInt(node.branches.length)];
    board = board.place(reply.point, opponentColor);
    _cursor = reply;
    if (reply.text != null) notes.add(reply.text!);
    if (reply.correctAnswer || reply.branches.isEmpty) {
      _finished = true;
      return PlayResult(
          PlayOutcome.solved, [(reply.point, opponentColor)], notes);
    }
    return PlayResult(
        PlayOutcome.advanced, [(reply.point, opponentColor)], notes);
  }

  List<(Point<int>, Stone)> solution() {
    var color = playerColor;
    final line = <(Point<int>, Stone)>[];
    for (final node in _cursor.solutionLine()) {
      line.add((node.point, color));
      color = color == Stone.black ? Stone.white : Stone.black;
    }
    return line;
  }

  List<(Point<int>, Stone)> _playLine(
      MoveNode from, Stone firstColor, List<String> notes) {
    final replies = <(Point<int>, Stone)>[];
    var node = from;
    var color = firstColor;
    while (node.branches.isNotEmpty) {
      node = node.branches.first;
      if (node.x < 0 || node.y < 0) break;
      board = board.place(node.point, color);
      replies.add((node.point, color));
      if (node.text != null) notes.add(node.text!);
      color = color == Stone.black ? Stone.white : Stone.black;
    }
    return replies;
  }
}
