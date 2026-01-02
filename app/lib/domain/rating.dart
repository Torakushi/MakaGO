import 'dart:math';

const minRating = 0.0;
const maxRating = 38.0;

String rankLabel(int rank) => rank < 30 ? '${30 - rank}k' : '${rank - 29}d';

String ratingLabel(double rating) => '~${rankLabel(rating.round())}';

double expectedScore(double rating, double puzzleRank) =>
    1 / (1 + pow(10, (puzzleRank - rating) / 4));

double updatedRating(
  double rating,
  double puzzleRank, {
  required bool solved,
  bool hintUsed = false,
  double k = 1.2,
}) {
  final expected = expectedScore(rating, puzzleRank);
  var delta = solved ? k * (1 - expected) : -k * expected;
  if (solved && hintUsed) delta /= 2;
  return (rating + delta).clamp(minRating, maxRating);
}

enum StartLevel {
  beginner(5, 'Beginner (25k)'),
  casual(15, 'Casual (15k)'),
  intermediate(22, 'Intermediate (8k)'),
  strong(28, 'Strong (2k)'),
  dan(31, 'Dan player');

  final int rank;
  final String label;
  const StartLevel(this.rank, this.label);
}
