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
  beginner(5),
  casual(15),
  intermediate(22),
  strong(28),
  dan(31);

  final int rank;
  const StartLevel(this.rank);
}
