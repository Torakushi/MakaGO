import 'dart:math';

int? medianInt(List<int> values) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}

(int current, int best) dayStreaks(Iterable<DateTime> stamps, DateTime now) {
  final days = stamps
      .map((d) => DateTime(d.year, d.month, d.day))
      .toSet()
      .toList()
    ..sort();
  if (days.isEmpty) return (0, 0);
  var best = 1;
  var run = 1;
  for (var i = 1; i < days.length; i++) {
    run = days[i].difference(days[i - 1]).inDays == 1 ? run + 1 : 1;
    best = max(best, run);
  }
  final today = DateTime(now.year, now.month, now.day);
  final gap = today.difference(days.last).inDays;
  return (gap > 1 ? 0 : run, best);
}

const rankBuckets = ['30k-20k', '19k-10k', '9k-1k', 'dan'];

String rankBucket(int rank) {
  if (rank <= 10) return rankBuckets[0];
  if (rank <= 20) return rankBuckets[1];
  if (rank <= 29) return rankBuckets[2];
  return rankBuckets[3];
}

String formatDuration(int ms) {
  final seconds = (ms / 1000).round();
  if (seconds < 60) return '${seconds}s';
  return '${seconds ~/ 60}min ${(seconds % 60).toString().padLeft(2, '0')}s';
}

// solved puzzles per day over the last [days] days, oldest first
List<int> solvedPerDay(Iterable<DateTime> solvedAt, DateTime now,
    {int days = 14}) {
  final today = DateTime(now.year, now.month, now.day);
  final counts = List.filled(days, 0);
  for (final d in solvedAt) {
    final day = DateTime(d.year, d.month, d.day);
    final back = today.difference(day).inDays;
    if (back >= 0 && back < days) counts[days - 1 - back]++;
  }
  return counts;
}
