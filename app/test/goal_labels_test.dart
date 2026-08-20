import 'package:flutter_test/flutter_test.dart';

import 'package:makago/data/models.dart';
import 'package:makago/engine/move_tree.dart';
import 'package:makago/goban/board.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/l10n/app_localizations_en.dart';
import 'package:makago/l10n/goal_labels.dart';

Puzzle puzzleWith({String? description, String? type}) => Puzzle(
  id: 1,
  collectionId: 2,
  name: 'x',
  rank: 18,
  description: description,
  board: const Board(width: 9, height: 9, stones: {}),
  root: MoveNode.fromJson(const {'x': -1, 'y': -1}),
  toPlay: Stone.black,
  type: type,
);

void main() {
  final AppLocalizations l10n = AppLocalizationsEn();

  test('a real description is left alone', () {
    final p = puzzleWith(
      description: 'Black to kill the corner.',
      type: 'life_and_death',
    );
    expect(goalHint(l10n, p), isNull);
  });

  test('an empty description falls back on the author type', () {
    expect(
      goalHint(l10n, puzzleWith(type: 'life_and_death')),
      l10n.goalLifeAndDeath,
    );
    expect(
      goalHint(l10n, puzzleWith(description: '', type: 'tesuji')),
      l10n.goalTesuji,
    );
  });

  test('a text that only names the side says nothing about the goal', () {
    for (final text in [
      'Black to play.',
      'White to play',
      'black to play.',
      ' White to play. ',
    ]) {
      expect(
        goalHint(l10n, puzzleWith(description: text, type: 'endgame')),
        l10n.goalEndgame,
        reason: text,
      );
    }
  });

  test('an unknown type has no fallback, the source text stays', () {
    expect(goalHint(l10n, puzzleWith(type: null)), isNull);
    expect(goalHint(l10n, puzzleWith(type: 'something_else')), isNull);
  });
}
