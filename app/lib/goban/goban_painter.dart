import 'dart:math';
import 'package:flutter/material.dart';

import '../engine/move_tree.dart';
import 'board.dart';
import 'goban_theme.dart';

class GobanPainter extends CustomPainter {
  final Board board;
  final ({int left, int top, int right, int bottom}) region;
  final Point<int>? lastMove;
  final Point<int>? ghost;
  final Point<int>? hintZone;
  final List<Point<int>> nextMoves;
  final List<BoardMark> marks;
  final Stone toPlay;
  final Set<Point<int>> dimmed;
  final Map<Point<int>, Stone> territory;
  final GobanTheme theme;

  GobanPainter({
    required this.board,
    required this.region,
    this.lastMove,
    this.ghost,
    this.hintZone,
    this.nextMoves = const [],
    this.marks = const [],
    this.toPlay = Stone.black,
    this.dimmed = const {},
    this.territory = const {},
    this.theme = GobanTheme.kaya,
  });

  int get _cols => region.right - region.left + 1;
  int get _rows => region.bottom - region.top + 1;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = min(size.width / _cols, size.height / _rows);
    final originX = (size.width - cell * _cols) / 2;
    final originY = (size.height - cell * _rows) / 2;

    Offset center(int x, int y) => Offset(
      originX + (x - region.left + 0.5) * cell,
      originY + (y - region.top + 0.5) * cell,
    );

    _paintWood(
      canvas,
      Rect.fromLTWH(originX, originY, cell * _cols, cell * _rows),
    );
    _paintGrid(canvas, cell, center);
    _paintHoshi(canvas, cell, center);

    for (final entry in board.stones.entries) {
      final p = entry.key;
      if (p.x < region.left || p.x > region.right) continue;
      if (p.y < region.top || p.y > region.bottom) continue;
      _paintStone(
        canvas,
        center(p.x, p.y),
        cell,
        entry.value,
        dim: dimmed.contains(p),
      );
    }

    for (final entry in territory.entries) {
      final p = entry.key;
      if (p.x < region.left || p.x > region.right) continue;
      if (p.y < region.top || p.y > region.bottom) continue;
      if (board.stones.containsKey(p) && !dimmed.contains(p)) continue;
      canvas.drawRect(
        Rect.fromCircle(center: center(p.x, p.y), radius: cell * 0.14),
        Paint()
          ..color = entry.value == Stone.black
              ? Colors.black.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.95),
      );
    }

    if (lastMove != null && board.stones.containsKey(lastMove)) {
      _paintLastMoveMarker(
        canvas,
        center(lastMove!.x, lastMove!.y),
        cell,
        board.stones[lastMove]!,
      );
    }

    if (hintZone != null) {
      final c = center(hintZone!.x, hintZone!.y);
      canvas.drawCircle(
        c,
        cell * 1.7,
        Paint()
          ..color = Colors.orangeAccent.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(
        c,
        cell * 1.7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2.0, cell * 0.08)
          ..color = theme.hintMark.withValues(alpha: 0.85),
      );
    }

    // the moves the tree offers, shown on fixed-mode puzzles
    for (final p in nextMoves) {
      if (p.x < region.left || p.x > region.right) continue;
      if (p.y < region.top || p.y > region.bottom) continue;
      final c = center(p.x, p.y);
      canvas.drawCircle(
        c,
        cell * 0.3,
        Paint()..color = Colors.amber.withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        c,
        cell * 0.3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, cell * 0.05)
          ..color = Colors.orange.withValues(alpha: 0.9),
      );
    }

    for (final mark in marks) {
      final p = mark.point;
      if (p.x < region.left || p.x > region.right) continue;
      if (p.y < region.top || p.y > region.bottom) continue;
      _paintMark(canvas, center(p.x, p.y), cell, mark);
    }

    if (ghost != null && !board.stones.containsKey(ghost)) {
      _paintGhost(canvas, center(ghost!.x, ghost!.y), cell);
    }
  }

  void _paintMark(Canvas canvas, Offset c, double cell, BoardMark mark) {
    final stone = board.stones[mark.point];
    final color = stone == Stone.black ? Colors.white : theme.markOnWhite;
    if (mark.isLetter) {
      if (stone == null) {
        canvas.drawCircle(c, cell * 0.34, Paint()..color = theme.wood);
      }
      final tp = TextPainter(
        text: TextSpan(
          text: mark.symbol,
          style: TextStyle(
            color: color,
            fontSize: cell * 0.55,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      return;
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, cell * 0.07)
      ..color = color;
    final r = cell * 0.28;
    switch (mark.symbol) {
      case 'triangle':
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx - r * 0.87, c.dy + r * 0.5)
          ..lineTo(c.dx + r * 0.87, c.dy + r * 0.5)
          ..close();
        canvas.drawPath(path, paint);
      case 'square':
        canvas.drawRect(Rect.fromCircle(center: c, radius: r * 0.85), paint);
      case 'circle':
        canvas.drawCircle(c, r, paint);
      case 'cross':
        canvas.drawLine(c - Offset(r, r), c + Offset(r, r), paint);
        canvas.drawLine(c + Offset(-r, r), c + Offset(r, -r), paint);
    }
  }

  // the board only, so a wide box shows the goban and not a wooden wall
  void _paintWood(Canvas canvas, Rect rect) {
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..color = theme.wood);
    final rng = Random(7);
    final grain = Paint()..color = theme.woodDark.withValues(alpha: 0.12);
    for (var i = 0; i < 14; i++) {
      final y = rect.top + rng.nextDouble() * rect.height;
      final h = 2.0 + rng.nextDouble() * 5.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.left, y, rect.width, h),
          const Radius.circular(3),
        ),
        grain,
      );
    }
    canvas.restore();
  }

  void _paintGrid(
    Canvas canvas,
    double cell,
    Offset Function(int, int) center,
  ) {
    final paint = Paint()
      ..color = theme.line
      ..strokeWidth = max(1.0, cell * 0.03);
    for (var x = region.left; x <= region.right; x++) {
      final top = region.top == 0
          ? center(x, 0)
          : center(x, region.top) - Offset(0, cell / 2);
      final bottom = region.bottom == board.height - 1
          ? center(x, board.height - 1)
          : center(x, region.bottom) + Offset(0, cell / 2);
      canvas.drawLine(top, bottom, paint);
    }
    for (var y = region.top; y <= region.bottom; y++) {
      final left = region.left == 0
          ? center(0, y)
          : center(region.left, y) - Offset(cell / 2, 0);
      final right = region.right == board.width - 1
          ? center(board.width - 1, y)
          : center(region.right, y) + Offset(cell / 2, 0);
      canvas.drawLine(left, right, paint);
    }
  }

  void _paintHoshi(
    Canvas canvas,
    double cell,
    Offset Function(int, int) center,
  ) {
    final paint = Paint()..color = theme.line;
    for (final p in board.hoshi) {
      if (p.x < region.left || p.x > region.right) continue;
      if (p.y < region.top || p.y > region.bottom) continue;
      canvas.drawCircle(center(p.x, p.y), cell * 0.09, paint);
    }
  }

  void _paintStone(
    Canvas canvas,
    Offset c,
    double cell,
    Stone stone, {
    bool dim = false,
  }) {
    final r = cell * 0.47;
    if (dim) {
      canvas.saveLayer(
        Rect.fromCircle(center: c, radius: r * 1.3),
        Paint()..color = Colors.white.withValues(alpha: 0.4),
      );
    }
    canvas.drawCircle(
      c + Offset(r * 0.08, r * 0.12),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    final gradient = stone == Stone.black
        ? const RadialGradient(
            center: Alignment(-0.35, -0.4),
            colors: [Color(0xFF666666), Color(0xFF111111), Color(0xFF000000)],
            stops: [0.0, 0.6, 1.0],
          )
        : const RadialGradient(
            center: Alignment(-0.35, -0.4),
            colors: [Color(0xFFFFFFFF), Color(0xFFF2F2F2), Color(0xFFCCCCCC)],
            stops: [0.0, 0.55, 1.0],
          );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = gradient.createShader(Rect.fromCircle(center: c, radius: r)),
    );
    if (dim) canvas.restore();
  }

  void _paintLastMoveMarker(Canvas canvas, Offset c, double cell, Stone stone) {
    canvas.drawCircle(
      c,
      cell * 0.24,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, cell * 0.05)
        ..color = stone == Stone.black ? Colors.white : Colors.black,
    );
  }

  void _paintGhost(Canvas canvas, Offset c, double cell) {
    final r = cell * 0.47;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = (toPlay == Stone.black ? Colors.black : Colors.white)
            .withValues(alpha: 0.45),
    );
    final cross = Paint()
      ..color = theme.ghostMark.withValues(alpha: 0.85)
      ..strokeWidth = max(1.5, cell * 0.04);
    canvas.drawLine(c - Offset(r * 1.6, 0), c + Offset(r * 1.6, 0), cross);
    canvas.drawLine(c - Offset(0, r * 1.6), c + Offset(0, r * 1.6), cross);
  }

  @override
  bool shouldRepaint(GobanPainter old) =>
      old.board != board ||
      old.region != region ||
      old.lastMove != lastMove ||
      old.ghost != ghost ||
      old.hintZone != hintZone ||
      old.nextMoves != nextMoves ||
      old.marks != marks ||
      old.toPlay != toPlay ||
      old.dimmed != dimmed ||
      old.territory != territory ||
      old.theme != theme;
}
