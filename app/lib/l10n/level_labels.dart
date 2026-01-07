import '../domain/rating.dart';
import 'app_localizations.dart';

extension StartLevelLabel on StartLevel {
  String label(AppLocalizations l10n) => switch (this) {
        StartLevel.beginner => l10n.levelBeginner,
        StartLevel.casual => l10n.levelCasual,
        StartLevel.intermediate => l10n.levelIntermediate,
        StartLevel.strong => l10n.levelStrong,
        StartLevel.dan => l10n.levelDan,
      };
}
