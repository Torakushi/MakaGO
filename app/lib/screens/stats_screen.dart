import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import '../domain/stats.dart';
import '../l10n/app_localizations.dart';

class StatsScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const StatsScreen({super.key, required this.repo, required this.user});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsData {
  final double? rating;
  final List<double> curve;
  final int attempts;
  final int solved;
  final int currentStreak;
  final int bestStreak;
  final int? medianMs;
  final List<(String, int, int?)> buckets;
  final List<int> perDay;
  final Map<String, (int, int)> bucketRates;

  const _StatsData({
    required this.rating,
    required this.curve,
    required this.attempts,
    required this.solved,
    required this.currentStreak,
    required this.bestStreak,
    required this.medianMs,
    required this.buckets,
    required this.perDay,
    required this.bucketRates,
  });
}

class _StatsScreenState extends State<StatsScreen> {
  _StatsData? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rating = await widget.user.rating();
    final rows = await widget.user.allAttempts();
    final ranks = await widget.repo
        .ranksOf(rows.map((r) => r['puzzle_id'] as int).toSet());

    final curve = [
      for (final r in rows)
        if (r['rating_after'] != null) (r['rating_after'] as num).toDouble()
    ];
    final solvedRows = rows.where((r) => r['solved'] == 1).toList();
    final (current, best) = dayStreaks(
      rows.map(
          (r) => DateTime.fromMillisecondsSinceEpoch(r['at'] as int)),
      DateTime.now(),
    );
    final durations = [
      for (final r in solvedRows)
        if (r['duration_ms'] != null) r['duration_ms'] as int
    ];

    final byBucket = <String, List<int>>{};
    final solvedByBucket = <String, int>{};
    for (final r in solvedRows) {
      final rank = ranks[r['puzzle_id'] as int];
      if (rank == null) continue;
      final bucket = rankBucket(rank);
      solvedByBucket[bucket] = (solvedByBucket[bucket] ?? 0) + 1;
      if (r['duration_ms'] != null) {
        byBucket.putIfAbsent(bucket, () => []).add(r['duration_ms'] as int);
      }
    }
    // attempts and solves per bucket
    final rates = <String, (int, int)>{};
    for (final r in rows) {
      final rank = ranks[r['puzzle_id'] as int];
      if (rank == null) continue;
      final b = rankBucket(rank);
      final (a, sv) = rates[b] ?? (0, 0);
      rates[b] = (a + 1, sv + (r['solved'] == 1 ? 1 : 0));
    }

    final buckets = [
      for (final b in rankBuckets)
        if (solvedByBucket.containsKey(b))
          (b, solvedByBucket[b]!, medianInt(byBucket[b] ?? []))
    ];

    if (!mounted) return;
    setState(() {
      _data = _StatsData(
        rating: rating,
        curve: curve,
        attempts: rows.length,
        solved: solvedRows.length,
        currentStreak: current,
        bestStreak: best,
        medianMs: medianInt(durations),
        buckets: buckets,
        perDay: solvedPerDay(
          solvedRows.map(
              (r) => DateTime.fromMillisecondsSinceEpoch(r['at'] as int)),
          DateTime.now(),
        ),
        bucketRates: rates,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stats)),
      body: data == null
          ? const Center(child: CircularProgressIndicator())
          : data.attempts == 0
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.noGamesYet,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (data.rating != null)
                      Center(
                        child: Text(
                          ratingLabel(data.rating!),
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ),
                    if (data.curve.length >= 2) ...[
                      const SizedBox(height: 16),
                      Text(l10n.ratingOverGames,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 160,
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _RatingCurvePainter(
                            points: data.curve,
                            line: Theme.of(context).colorScheme.primary,
                            grid: Theme.of(context).colorScheme.outlineVariant,
                            ink: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _tileRows(context, [
                      _tile(context, '${data.attempts}', l10n.attemptsCaption),
                      _tile(
                          context,
                          '${(100 * data.solved / data.attempts).round()}%',
                          l10n.solvedCaption),
                      _tile(context, l10n.streakValue(data.currentStreak),
                          l10n.streakCaption(
                              l10n.streakValue(data.bestStreak))),
                      if (data.medianMs != null)
                        _tile(context, formatDuration(data.medianMs!),
                            l10n.medianSolve),
                    ]),
                    if (data.solved == 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Text(
                          l10n.nothingSolvedYet,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant),
                        ),
                      ),
                    if (data.perDay.any((n) => n > 0)) ...[
                      const SizedBox(height: 24),
                      Text(l10n.solvedPerDay,
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 90,
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _PerDayPainter(
                            counts: data.perDay,
                            color: Theme.of(context).colorScheme.primary,
                            axis: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                    ],
                    if (data.buckets.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(l10n.byLevel,
                          style: Theme.of(context).textTheme.titleSmall),
                      for (final (label, solved, median) in data.buckets)
                        _bucketRow(context, l10n, data, label, solved, median),
                    ],
                  ],
                ),
    );
  }

  // too few attempts, the rate means nothing
  static const _minForRate = 5;

  Widget _bucketRow(BuildContext context, AppLocalizations l10n,
      _StatsData data, String label, int solved, int? median) {
    final (tries, won) = data.bucketRates[label] ?? (0, 0);
    final rate = tries >= _minForRate ? won / tries : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(
                rate == null
                    ? l10n.nSolved(solved)
                    : '${(rate * 100).round()}%  ·  ${l10n.nSolved(solved)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (median != null) ...[
                const SizedBox(width: 8),
                Text(formatDuration(median),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
          if (rate != null) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: rate, minHeight: 6),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, String value, String caption) {
    return Column(
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        Text(
          caption,
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  // four captions across cut words in half at a big text size, go two by two
  Widget _tileRows(BuildContext context, List<Widget> tiles) {
    final perRow =
        MediaQuery.textScalerOf(context).scale(14) > 20 ? 2 : tiles.length;
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += perRow) {
      final slice = tiles.skip(i).take(perRow).toList();
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final t in slice) Expanded(child: t)],
      ));
    }
    return Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            rows[i],
          ]
        ]);
  }
}

class _RatingCurvePainter extends CustomPainter {
  final List<double> points;
  final Color line;
  final Color grid;
  final Color ink;

  _RatingCurvePainter({
    required this.points,
    required this.line,
    required this.grid,
    required this.ink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 36.0;
    final plot = Rect.fromLTRB(leftPad, 8, size.width - 8, size.height - 8);

    // whole ranks only, else three labels show the same rank
    var lo = points.reduce((a, b) => a < b ? a : b).floorToDouble();
    var hi = points.reduce((a, b) => a > b ? a : b).ceilToDouble();
    if (hi - lo < 2) {
      final mid = ((hi + lo) / 2).roundToDouble();
      lo = mid - 1;
      hi = mid + 1;
    } else if ((hi - lo) % 2 != 0) {
      hi += 1;
    }
    if (lo < 0) {
      hi -= lo;
      lo = 0;
    }

    double y(double v) =>
        plot.bottom - (v - lo) / (hi - lo) * plot.height;
    double x(int i) =>
        points.length == 1
            ? plot.center.dx
            : plot.left + i / (points.length - 1) * plot.width;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final v in [lo, (lo + hi) / 2, hi]) {
      canvas.drawLine(Offset(plot.left, y(v)), Offset(plot.right, y(v)),
          gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: rankLabel(v.round()),
          style: TextStyle(color: ink, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y(v) - tp.height / 2));
    }

    final path = Path()..moveTo(x(0), y(points[0]));
    for (var i = 1; i < points.length; i++) {
      path.lineTo(x(i), y(points[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
        Offset(x(points.length - 1), y(points.last)), 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_RatingCurvePainter old) =>
      old.points != points || old.line != line;
}

class _PerDayPainter extends CustomPainter {
  final List<int> counts;
  final Color color;
  final Color axis;

  _PerDayPainter({required this.counts, required this.color, required this.axis});

  @override
  void paint(Canvas canvas, Size size) {
    if (counts.isEmpty) return;
    final peak = counts.reduce(max);
    if (peak == 0) return;
    final slot = size.width / counts.length;
    final barWidth = slot * 0.6;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height),
        Paint()..color = axis);
    for (var i = 0; i < counts.length; i++) {
      if (counts[i] == 0) continue;
      final h = (size.height - 4) * counts[i] / peak;
      final left = i * slot + (slot - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - h, barWidth, h),
          const Radius.circular(2),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_PerDayPainter old) =>
      !listEquals(old.counts, counts) || old.color != color;
}
