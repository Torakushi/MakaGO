import 'package:flutter_test/flutter_test.dart';

import 'package:makago/domain/puzzle_type.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/l10n/app_localizations_en.dart';

void main() {
  final AppLocalizations l10n = AppLocalizationsEn();

  test('known types get their localized name', () {
    expect(puzzleTypeName(l10n, 'life_and_death'), l10n.typeLifeAndDeath);
    expect(puzzleTypeName(l10n, 'tesuji'), l10n.typeTesuji);
    expect(puzzleTypeName(l10n, 'joseki'), l10n.typeJoseki);
    expect(puzzleTypeName(l10n, 'fuseki'), l10n.typeFuseki);
    expect(puzzleTypeName(l10n, 'best_move'), l10n.typeBestMove);
    expect(puzzleTypeName(l10n, 'endgame'), l10n.typeEndgame);
    expect(puzzleTypeName(l10n, 'elementary'), l10n.typeElementary);
  });

  test('an unknown type is returned as is', () {
    expect(puzzleTypeName(l10n, 'made_up'), 'made_up');
    expect(puzzleTypeName(l10n, ''), '');
  });
}
