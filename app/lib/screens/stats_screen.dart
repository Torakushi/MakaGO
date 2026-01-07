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

  const _StatsData({
    required this.rating,
    required this.curve,
    required this.attempts,
    required this.solved,
    required this.currentStreak,
    required this.bestStreak,
    required this.medianMs,
    required this.buckets,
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
                    Row(
                      children: [
                        _tile(context, '${data.attempts}',
                            l10n.attemptsCaption),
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
                      ],
                    ),
                    if (data.buckets.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(l10n.byLevel,
                          style: Theme.of(context).textTheme.titleSmall),
                      for (final (label, solved, median) in data.buckets)
                        ListTile(
                          dense: true,
                          title: Text(label),
                          subtitle: Text(l10n.nSolved(solved)),
                          trailing:
                              median == null ? null : Text(formatDuration(median)),
                        ),
                    ],
                  ],
                ),
    );
  }

  Widget _tile(BuildContext context, String value, String caption) {
    return Expanded(
      child: Column(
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
      ),
    );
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

    var lo = points.reduce((a, b) => a < b ? a : b);
    var hi = points.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      final mid = (hi + lo) / 2;
      lo = mid - 0.5;
      hi = mid + 0.5;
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
