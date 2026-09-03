import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/domain/maka_bot.dart';
import 'package:makago/engine/katago_client.dart';

AnalysisResult resultWith({
  List<AnalysisMove> moves = const [],
  List<double> policy = const [],
}) => AnalysisResult(0.5, 0, moves, const [], policy);

List<double> policyFor(int size, Map<int, double> values) {
  final policy = List.filled(size * size + 1, -1.0);
  values.forEach((i, v) => policy[i] = v);
  return policy;
}

void main() {
  test('a strong dan bot plays the best searched move', () {
    final result = resultWith(
      moves: const [
        AnalysisMove(Point(3, 3), 0.6, 2),
        AnalysisMove(Point(5, 5), 0.55, 1),
      ],
      policy: policyFor(9, {40: 0.9}),
    );
    // searchShare(38) is one, no sampling left
    final move = pickBotMove(result, 38, Random(1), width: 9, height: 9);
    expect(move, const Point(3, 3));
    // the best one refused, the next searched move comes up
    expect(
      pickBotMove(
        result,
        38,
        Random(1),
        width: 9,
        height: 9,
        refused: {const Point(3, 3)},
      ),
      const Point(5, 5),
    );
  });

  test('a low dan mixes searched and sampled moves', () {
    final result = resultWith(
      moves: const [AnalysisMove(Point(3, 3), 0.6, 2)],
      policy: policyFor(9, {40: 0.9}),
    );
    final seen = <Point<int>?>{};
    for (var seed = 0; seed < 60; seed++) {
      seen.add(pickBotMove(result, 30, Random(seed), width: 9, height: 9));
    }
    // both the searched best and the sampled policy point show up
    expect(seen, {const Point(3, 3), const Point(4, 4)});
  });

  test('a kyu bot samples the policy and skips illegal points', () {
    final result = resultWith(policy: policyFor(9, {30: 0.9}));
    for (var seed = 0; seed < 10; seed++) {
      expect(
        pickBotMove(result, 15, Random(seed), width: 9, height: 9),
        const Point(3, 3),
      );
    }
  });

  test('a flat policy spreads the weak bot moves around', () {
    final result = resultWith(
      policy: policyFor(9, {10: 0.4, 20: 0.3, 30: 0.3}),
    );
    final seen = <Point<int>?>{};
    for (var seed = 0; seed < 40; seed++) {
      seen.add(pickBotMove(result, 2, Random(seed), width: 9, height: 9));
    }
    expect(seen.length, greaterThan(1));
  });

  test('pass wins when nothing else is playable', () {
    final size = 9;
    final passOnly = policyFor(size, {size * size: 1.0});
    final result = resultWith(policy: passOnly);
    expect(pickBotMove(result, 15, Random(1), width: 9, height: 9), isNull);
    // refused everywhere leads to pass too
    final onePoint = resultWith(policy: policyFor(size, {30: 1.0}));
    expect(
      pickBotMove(
        onePoint,
        15,
        Random(1),
        width: 9,
        height: 9,
        refused: {const Point(3, 3)},
      ),
      isNull,
    );
  });

  test('temperature rises as the rank drops', () {
    // strictly monotone over the whole scale, whatever the segment
    for (var rank = 0; rank < 29; rank++) {
      expect(
        botTemperature(rank),
        greaterThan(botTemperature(rank + 1)),
        reason: 'rank $rank',
      );
    }
    // measured anchors, 12k and 20k
    expect(botTemperature(18), 1.079);
    expect(botTemperature(10), 1.556);
    expect(botTemperature(30), botTemperature(29));
    expect(botVisits(31), greaterThan(botVisits(15)));
    expect(botVisits(38), greaterThan(botVisits(31)));
    expect(searchShare(29), 0);
    expect(searchShare(30), lessThan(searchShare(33)));
    expect(searchShare(38), 1);
  });

  test('the ladder steps down on a win, up on a loss, and clamps', () {
    expect(updatedMakaRating(15, 0, makaWon: true), 14);
    expect(updatedMakaRating(15, 0, makaWon: false), 16);
    expect(updatedMakaRating(15, 10, makaWon: true), 14.5);
    expect(updatedMakaRating(0.3, 0, makaWon: true), 0);
    expect(updatedMakaRating(37.8, 0, makaWon: false), 38);
  });
}
