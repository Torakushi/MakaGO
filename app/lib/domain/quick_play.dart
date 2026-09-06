import 'dart:math';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import 'calibration.dart';

const solvedCooldown = Duration(days: 7);

class QuickPlayPicker {
  final PuzzleRepository puzzles;
  final UserRepository user;
  final Calibration? calibration;
  final Random _rng;

  QuickPlayPicker({
    required this.puzzles,
    required this.user,
    this.calibration,
    Random? rng,
  }) : _rng = rng ?? Random();

  Future<PuzzleSummary?> next(
    double rating, {
    Set<int> excluded = const {},
  }) async {
    final progress = await user.allProgress();
    final hidden = await user.hiddenPuzzles();
    final spaced = await user.boolSetting(
      UserRepository.settingSpacedRepetition,
      fallback: true,
    );
    final now = DateTime.now();

    bool eligible(PuzzleSummary p) {
      if (excluded.contains(p.id) || hidden.contains(p.id)) return false;
      final seen = progress[p.id];
      if (seen == null || seen.status != ProgressStatus.solved) return true;
      if (!spaced) return false;
      final solvedAt = seen.solvedAt;
      return solvedAt != null && now.difference(solvedAt) > solvedCooldown;
    }

    double effective(PuzzleSummary p) {
      final cal = calibration;
      if (cal == null || p.rank == null) return (p.rank ?? 0).toDouble();
      return cal.effectiveRank(
        puzzleId: p.id,
        collectionId: p.collectionId,
        rank: p.rank!,
      );
    }

    final center = rating.round();
    final margin = calibration == null ? 0 : maxBias.ceil();
    for (final window in const [3, 6, 12, 39]) {
      final candidates = await puzzles.candidates(
        center - window - margin,
        center + window + margin,
      );
      final pool = candidates
          .where(eligible)
          .where((p) => (effective(p) - rating).abs() <= window + 0.5)
          .toList();
      if (pool.isNotEmpty) return pool[_rng.nextInt(pool.length)];
    }
    return null;
  }
}
