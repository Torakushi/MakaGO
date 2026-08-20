import '../data/models.dart';
import 'app_localizations.dart';

// texts that only name the side to move: nothing there about the goal
final _sideOnly = RegExp(
  r'^(black|white)\s+to\s+play\.?$',
  caseSensitive: false,
);

bool _saysNothing(String? description) {
  final text = description?.trim() ?? '';
  return text.isEmpty || _sideOnly.hasMatch(text);
}

// half the ogs pool has no goal in its text, the author type is all we have
String? goalHint(AppLocalizations l10n, Puzzle puzzle) {
  if (!_saysNothing(puzzle.description)) return null;
  return switch (puzzle.type) {
    'life_and_death' => l10n.goalLifeAndDeath,
    'tesuji' => l10n.goalTesuji,
    'joseki' => l10n.goalJoseki,
    'fuseki' => l10n.goalFuseki,
    'endgame' => l10n.goalEndgame,
    'best_move' || 'elementary' => l10n.goalBestMove,
    _ => null,
  };
}
