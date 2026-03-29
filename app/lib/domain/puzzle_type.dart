import '../l10n/app_localizations.dart';

String puzzleTypeName(AppLocalizations l10n, String type) => switch (type) {
      'life_and_death' => l10n.typeLifeAndDeath,
      'tesuji' => l10n.typeTesuji,
      'joseki' => l10n.typeJoseki,
      'fuseki' => l10n.typeFuseki,
      'best_move' => l10n.typeBestMove,
      'endgame' => l10n.typeEndgame,
      'elementary' => l10n.typeElementary,
      _ => type,
    };
