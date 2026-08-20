import 'package:flutter_test/flutter_test.dart';

import 'package:makago/domain/stats.dart';

void main() {
  test('median of ints', () {
    expect(medianInt([]), isNull);
    expect(medianInt([7]), 7);
    expect(medianInt([1, 9, 5]), 5);
    expect(medianInt([1, 3, 5, 9]), 4);
  });

  test('day streaks count consecutive days', () {
    final now = DateTime(2026, 8, 7, 22);
    DateTime d(int day, [int hour = 10]) => DateTime(2026, 8, day, hour);

    expect(dayStreaks([], now), (0, 0));
    expect(dayStreaks([d(7), d(7, 15)], now), (1, 1));
    expect(dayStreaks([d(5), d(6), d(7)], now), (3, 3));
    expect(dayStreaks([d(1), d(2), d(3), d(5)], now), (0, 3));
    expect(dayStreaks([d(1), d(2), d(3), d(6)], now), (1, 3));
    expect(dayStreaks([d(1), d(2), d(6), d(7)], now), (2, 2));
  });

  test('yesterday keeps the current streak alive', () {
    final now = DateTime(2026, 8, 7, 8);
    final stamps = [DateTime(2026, 8, 5), DateTime(2026, 8, 6)];
    expect(dayStreaks(stamps, now), (2, 2));
  });

  test('rank buckets', () {
    expect(rankBucket(0), '30k-20k');
    expect(rankBucket(10), '30k-20k');
    expect(rankBucket(11), '19k-10k');
    expect(rankBucket(20), '19k-10k');
    expect(rankBucket(21), '9k-1k');
    expect(rankBucket(29), '9k-1k');
    expect(rankBucket(30), 'dan');
    expect(rankBucket(38), 'dan');
  });

  test('duration formatting', () {
    expect(formatDuration(4200), '4s');
    expect(formatDuration(59400), '59s');
    expect(formatDuration(65000), '1min 05s');
    expect(formatDuration(125000), '2min 05s');
  });

  group('solved per day', () {
    final now = DateTime(2026, 8, 16, 14);
    test('counts land on the right day, today last', () {
      final bars = solvedPerDay(
        [
          DateTime(2026, 8, 16, 9),
          DateTime(2026, 8, 16, 21),
          DateTime(2026, 8, 15, 8),
        ],
        now,
        days: 3,
      );
      expect(bars, [0, 1, 2]);
    });

    test('anything older than the window is dropped', () {
      final bars = solvedPerDay([DateTime(2026, 7, 1)], now, days: 3);
      expect(bars, [0, 0, 0]);
    });
  });
}
