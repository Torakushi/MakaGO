import 'dart:math';

import '../goban/board.dart';
import 'move_tree.dart';

enum PlayOutcome { advanced, solved, wrong, illegal }

class PlayResult {
  final PlayOutcome outcome;

  final List<(Point<int>, Stone)> replies;

  final List<String> notes;

  const PlayResult(
    this.outcome, [
    this.replies = const [],
    this.notes = const [],
  ]);
}

class PuzzleEngine {
  final MoveNode root;
  final Stone playerColor;

  // false = the player plays both colors, one tree step per tap
  final bool autoReply;
  final Random _rng;

  Board board;
  MoveNode _cursor;
  Stone _turn;
  bool _finished = false;
  final List<(Board, MoveNode, Stone)> _history = [];

  PuzzleEngine({
    required this.root,
    required this.board,
    required this.playerColor,
    this.autoReply = true,
    Random? rng,
  }) : _cursor = root,
       _turn = playerColor,
       _rng = rng ?? Random();

  Stone get opponentColor =>
      playerColor == Stone.black ? Stone.white : Stone.black;

  bool get finished => _finished;

  Stone get toPlay => _turn;

  List<BoardMark> get marks => _cursor.marks;

  List<Point<int>> get nextMoves => [
    for (final b in _cursor.branches)
      if (b.x >= 0 && b.y >= 0) b.point,
  ];

  bool get canUndo => _history.isNotEmpty;

  // back to just before the last play, a wrong move included
  Point<int>? undo() {
    if (_history.isEmpty) return null;
    final (board_, cursor, turn) = _history.removeLast();
    board = board_;
    _cursor = cursor;
    _turn = turn;
    _finished = false;
    return cursor == root ? null : cursor.point;
  }

  PlayResult play(Point<int> p) {
    if (_finished || board.stones.containsKey(p)) {
      return const PlayResult(PlayOutcome.wrong);
    }
    if (board.isSuicide(p, _turn)) {
      return const PlayResult(PlayOutcome.illegal);
    }
    _history.add((board, _cursor, _turn));
    final node = _cursor.childAt(p);

    if (node == null) {
      board = board.place(p, _turn);
      _finished = true;
      return const PlayResult(PlayOutcome.wrong);
    }

    if (!autoReply) return _step(node);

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

    // OGS rule: a dead end without correct_answer is a failure
    if (node.branches.isEmpty) {
      _finished = true;
      return PlayResult(PlayOutcome.wrong, const [], notes);
    }
    final reply = node.branches[_rng.nextInt(node.branches.length)];
    board = board.place(reply.point, opponentColor);
    _cursor = reply;
    if (reply.text != null) notes.add(reply.text!);
    if (reply.correctAnswer) {
      _finished = true;
      return PlayResult(PlayOutcome.solved, [
        (reply.point, opponentColor),
      ], notes);
    }
    // authors often flag the refutation reply, not the player's move
    if (reply.wrongAnswer) {
      final replies = [
        (reply.point, opponentColor),
        ..._playLine(reply, playerColor, notes),
      ];
      _finished = true;
      return PlayResult(PlayOutcome.wrong, replies, notes);
    }
    if (reply.branches.isEmpty) {
      _finished = true;
      return PlayResult(PlayOutcome.wrong, [
        (reply.point, opponentColor),
      ], notes);
    }
    return PlayResult(PlayOutcome.advanced, [
      (reply.point, opponentColor),
    ], notes);
  }

  PlayResult _step(MoveNode node) {
    board = board.place(node.point, _turn);
    _cursor = node;
    _turn = _turn == Stone.black ? Stone.white : Stone.black;
    final notes = [if (node.text != null) node.text!];
    if (node.wrongAnswer) {
      _finished = true;
      return PlayResult(PlayOutcome.wrong, const [], notes);
    }
    if (node.correctAnswer) {
      _finished = true;
      return PlayResult(PlayOutcome.solved, const [], notes);
    }
    if (node.branches.isEmpty) {
      _finished = true;
      return PlayResult(PlayOutcome.wrong, const [], notes);
    }
    return PlayResult(PlayOutcome.advanced, const [], notes);
  }

  List<(Point<int>, Stone)> solution() {
    var color = _turn;
    final line = <(Point<int>, Stone)>[];
    for (final node in _cursor.solutionLine()) {
      line.add((node.point, color));
      color = color == Stone.black ? Stone.white : Stone.black;
    }
    return line;
  }

  List<(Point<int>, Stone)> _playLine(
    MoveNode from,
    Stone firstColor,
    List<String> notes,
  ) {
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
