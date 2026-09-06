import 'dart:math';

import '../engine/katago_client.dart';
import 'rating.dart';

// strength per OGS rank 0..38, shaped by self play and anchored against
// the katago human SL model, method and data in tools/calibration. Kyu
// ranks sample the raw policy with a temperature. Dan ranks mix in the
// searched best move with a probability that grows to one, because
// sharpening the policy alone saturates. Labels are honest from 10k up,
// below that the anchor gets noisy and the ladder compensates
int botVisits(int rank) => rank >= 30 ? 16 + (rank - 30) * 10 : 8;

// one temperature per kyu rank, index 0 is 30k. Ranks 12k and stronger
// are anchored against the human SL model, weaker ranks come from a self
// play chain hung on the 12k point, because the human ladder compresses
// down there. Method and data in tools/calibration
const _kyuTemperature = [
  2.328,
  2.199,
  2.085,
  1.980,
  1.884,
  1.805,
  1.729,
  1.675,
  1.635,
  1.595,
  1.556,
  1.519,
  1.467,
  1.403,
  1.341,
  1.278,
  1.208,
  1.142,
  1.079,
  1.031,
  0.982,
  0.932,
  0.879,
  0.821,
  0.759,
  0.691,
  0.619,
  0.541,
  0.466,
  0.449,
];

double botTemperature(int rank) => rank >= 30 ? 0.449 : _kyuTemperature[rank];

double searchShare(int rank) {
  if (rank < 30) return 0;
  return min(1, 0.3 + (rank - 30) * 0.12);
}

// the move the bot plays, null means pass. refused holds points the game
// rejected (superko...), the caller retries without them
Point<int>? pickBotMove(
  AnalysisResult result,
  int rank,
  Random rng, {
  required int width,
  required int height,
  Set<Point<int>> refused = const {},
}) {
  if (rng.nextDouble() < searchShare(rank) || result.policy.isEmpty) {
    for (final m in result.bestMoves) {
      if (!refused.contains(m.point)) return m.point;
    }
    if (result.policy.isEmpty) return null;
  }
  final t = botTemperature(rank);
  final points = <Point<int>?>[];
  final weights = <double>[];
  var total = 0.0;
  for (var i = 0; i < result.policy.length; i++) {
    final p = result.policy[i];
    if (p <= 0) continue;
    final point = i == width * height ? null : Point(i % width, i ~/ width);
    if (point != null && refused.contains(point)) continue;
    final w = pow(p, 1 / t).toDouble();
    points.add(point);
    weights.add(w);
    total += w;
  }
  if (points.isEmpty) return null;
  var draw = rng.nextDouble() * total;
  for (var i = 0; i < points.length; i++) {
    draw -= weights[i];
    if (draw <= 0) return points[i];
  }
  return points.last;
}

// the ladder: a win means she was too strong, one step down, a loss one
// step up. Bigger steps while young because the seed is only a guess
double updatedMakaRating(double rating, int games, {required bool makaWon}) {
  final step = games < 5 ? 1.0 : 0.5;
  return (makaWon ? rating - step : rating + step).clamp(minRating, maxRating);
}
