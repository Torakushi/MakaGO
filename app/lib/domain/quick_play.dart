import 'dart:math';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';

const solvedCooldown = Duration(days: 7);

class QuickPlayPicker {
  final PuzzleRepository puzzles;
  final UserRepository user;
  final Random _rng;

  QuickPlayPicker({required this.puzzles, required this.user, Random? rng})
      : _rng = rng ?? Random();

  Future<PuzzleSummary?> next(double rating,
      {Set<int> excluded = const {}}) async {
    final progress = await user.allProgress();
    final spaced = await user
        .boolSetting(UserRepository.settingSpacedRepetition, fallback: true);
    final now = DateTime.now();

    bool eligible(PuzzleSummary p) {
      if (excluded.contains(p.id)) return false;
      final seen = progress[p.id];
      if (seen == null || seen.status != ProgressStatus.solved) return true;
      if (!spaced) return false;
      final solvedAt = seen.solvedAt;
      return solvedAt != null && now.difference(solvedAt) > solvedCooldown;
    }

    final center = rating.round();
    for (final window in const [3, 6, 12, 39]) {
      final candidates =
          await puzzles.candidates(center - window, center + window);
      final pool = candidates.where(eligible).toList();
      if (pool.isNotEmpty) return pool[_rng.nextInt(pool.length)];
    }
    return null;
  }
}
