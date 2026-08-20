import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/move_tree.dart';
import 'board.dart';
import 'goban_painter.dart';
import 'goban_theme.dart';

class GobanView extends StatefulWidget {
  final Board board;
  final Stone toPlay;
  final Point<int>? lastMove;
  final Point<int>? hintZone;
  final List<Point<int>> nextMoves;
  final List<BoardMark> marks;
  final bool zoomed;
  final bool tapDirect;
  final void Function(Point<int>)? onPlay;
  final void Function(Point<int>)? onTapStone;
  // a stone is waiting for its second tap, the screen can say so
  final VoidCallback? onGhost;
  final Set<Point<int>> dimmed;
  final Map<Point<int>, Stone> territory;

  const GobanView({
    super.key,
    required this.board,
    this.toPlay = Stone.black,
    this.lastMove,
    this.hintZone,
    this.nextMoves = const [],
    this.marks = const [],
    this.zoomed = true,
    this.tapDirect = false,
    this.onPlay,
    this.onTapStone,
    this.onGhost,
    this.dimmed = const {},
    this.territory = const {},
  });

  @override
  State<GobanView> createState() => _GobanViewState();
}

class _GobanViewState extends State<GobanView> {
  Point<int>? _ghost;

  @override
  void didUpdateWidget(GobanView old) {
    super.didUpdateWidget(old);
    if (old.board != widget.board || old.zoomed != widget.zoomed) {
      _ghost = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    var region = widget.zoomed
        ? widget.board.regionOfInterest()
        : (
            left: 0,
            top: 0,
            right: widget.board.width - 1,
            bottom: widget.board.height - 1,
          );
    final hint = widget.hintZone;
    if (hint != null) {
      region = (
        left: min(region.left, max(0, hint.x - 1)),
        top: min(region.top, max(0, hint.y - 1)),
        right: max(region.right, min(widget.board.width - 1, hint.x + 1)),
        bottom: max(region.bottom, min(widget.board.height - 1, hint.y + 1)),
      );
    }
    for (final mark in widget.marks) {
      region = (
        left: min(region.left, mark.point.x),
        top: min(region.top, mark.point.y),
        right: max(region.right, min(widget.board.width - 1, mark.point.x)),
        bottom: max(region.bottom, min(widget.board.height - 1, mark.point.y)),
      );
    }
    for (final p in widget.nextMoves) {
      region = (
        left: min(region.left, p.x),
        top: min(region.top, p.y),
        right: max(region.right, min(widget.board.width - 1, p.x)),
        bottom: max(region.bottom, min(widget.board.height - 1, p.y)),
      );
    }
    final cols = region.right - region.left + 1;
    final rows = region.bottom - region.top + 1;

    return AspectRatio(
      aspectRatio: cols / rows,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final cell = min(size.width / cols, size.height / rows);
          final originX = (size.width - cell * cols) / 2;
          final originY = (size.height - cell * rows) / 2;

          return ValueListenableBuilder<GobanTheme>(
            valueListenable: appGobanTheme,
            builder: (context, gobanTheme, _) => GestureDetector(
              onTapUp: (details) {
                final x =
                    region.left +
                    ((details.localPosition.dx - originX) / cell).floor();
                final y =
                    region.top +
                    ((details.localPosition.dy - originY) / cell).floor();
                final p = Point(x, y);
                if (x < region.left || x > region.right) return;
                if (y < region.top || y > region.bottom) return;
                if (widget.board.stones.containsKey(p)) {
                  if (widget.onTapStone != null) {
                    HapticFeedback.lightImpact();
                    widget.onTapStone!(p);
                  }
                  return;
                }
                if (widget.tapDirect) {
                  HapticFeedback.lightImpact();
                  widget.onPlay?.call(p);
                  return;
                }
                if (_ghost == p) {
                  HapticFeedback.lightImpact();
                  widget.onPlay?.call(p);
                  setState(() => _ghost = null);
                } else {
                  HapticFeedback.selectionClick();
                  setState(() => _ghost = p);
                  widget.onGhost?.call();
                }
              },
              child: CustomPaint(
                size: size,
                painter: GobanPainter(
                  board: widget.board,
                  region: region,
                  lastMove: widget.lastMove,
                  ghost: _ghost,
                  hintZone: widget.hintZone,
                  nextMoves: widget.nextMoves,
                  marks: widget.marks,
                  toPlay: widget.toPlay,
                  dimmed: widget.dimmed,
                  territory: widget.territory,
                  theme: gobanTheme,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
