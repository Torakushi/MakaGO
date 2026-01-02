import '../data/user_repository.dart';
import 'rating.dart';

const maxBias = 4.0;
const puzzleK = 2.0;
const biasK = 0.3;

class Calibration {
  final UserRepository user;
  final Map<int, RatingSample> _puzzleRatings;
  final Map<int, RatingSample> _biases;

  Calibration._(this.user, this._puzzleRatings, this._biases);

  static Future<Calibration> load(UserRepository user) async => Calibration._(
        user,
        await user.puzzleRatings(),
        await user.collectionBiases(),
      );

  double bias(int collectionId) =>
      (_biases[collectionId]?.value ?? 0).clamp(-maxBias, maxBias);

  double effectiveRank(
          {required int puzzleId,
          required int collectionId,
          required int rank}) =>
      (_puzzleRatings[puzzleId]?.value ?? rank + bias(collectionId))
          .clamp(minRating, maxRating);

  Future<void> recordRankedResult({
    required int puzzleId,
    required int collectionId,
    required int rank,
    required double playerRating,
    required bool solved,
    int? durationMs,
  }) async {
    final effective = effectiveRank(
        puzzleId: puzzleId, collectionId: collectionId, rank: rank);
    final expected = expectedScore(playerRating, effective);
    final actual = solved ? 1.0 : 0.0;

    var weight = 1.0;
    if (solved && durationMs != null) {
      if (durationMs < 30000) weight = 1.3;
      if (durationMs > 120000) weight = 0.7;
    }

    final games = (_puzzleRatings[puzzleId]?.games ?? 0) + 1;
    final newRating = (effective - puzzleK * weight * (actual - expected))
        .clamp(minRating, maxRating);
    _puzzleRatings[puzzleId] = RatingSample(newRating, games);
    await user.setPuzzleRating(puzzleId, newRating, games);

    final samples = (_biases[collectionId]?.games ?? 0) + 1;
    final newBias = ((_biases[collectionId]?.value ?? 0) +
            biasK * (expected - actual))
        .clamp(-maxBias, maxBias);
    _biases[collectionId] = RatingSample(newBias, samples);
    await user.setCollectionBias(collectionId, newBias, samples);
  }
}
