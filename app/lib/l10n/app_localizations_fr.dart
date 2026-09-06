// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get quickPlay => 'Partie rapide';

  @override
  String get collections => 'Collections';

  @override
  String get learn => 'Apprendre';

  @override
  String get stats => 'Stats';

  @override
  String get about => 'À propos';

  @override
  String get aboutCodeTitle => 'Code';

  @override
  String get aboutCodeBody =>
      'GPL-3.0-only, avec la clause 7(b) ci-dessus : un fork peut être renommé, modifié et vendu, mais il doit continuer à dire d\'où il vient.';

  @override
  String get aboutContentTitle => 'Tutoriels, Maka et l\'icône';

  @override
  String get aboutContentBody =>
      'CC BY-NC-SA 4.0. Créditer Torakushi, remettre le lien, garder la même licence, pas d\'usage commercial.';

  @override
  String get aboutPuzzlesTitle => 'Problèmes venant d\'OGS';

  @override
  String get aboutPuzzlesBody =>
      'Environ 26000 problèmes ont été récupérés une fois sur online-go.com. Ils ont été écrits par les utilisateurs d\'OGS, MakaGO ne revendique aucun droit dessus et les distribue juste pour étudier hors ligne. Un auteur qui veut retirer une collection peut ouvrir une issue, elle part à la version suivante.';

  @override
  String get aboutThirdParty => 'Licences tierces';

  @override
  String get lexicon => 'Lexique du Go';

  @override
  String get searchTerms => 'Rechercher un terme';

  @override
  String get readMore => 'En savoir plus';

  @override
  String get noTermFound => 'Aucun terme ne correspond. Essaie un autre mot.';

  @override
  String get tapToTry => 'Touche le plateau pour essayer';

  @override
  String get tryDone => 'C\'est l\'idée';

  @override
  String get gobanTheme => 'Plateau';

  @override
  String get gobanThemeHint =>
      'Les couleurs du goban, indépendantes du thème de l\'application';

  @override
  String get gobanKaya => 'Kaya clair';

  @override
  String get gobanWalnut => 'Noyer sombre';

  @override
  String get gobanSlate => 'Ardoise';

  @override
  String get display => 'Affichage';

  @override
  String get solvedPerDay => 'Résolus par jour, deux dernières semaines';

  @override
  String get filterType => 'Type';

  @override
  String get typeLifeAndDeath => 'Vie et mort';

  @override
  String get typeTesuji => 'Tesuji';

  @override
  String get typeJoseki => 'Joseki';

  @override
  String get typeFuseki => 'Fuseki';

  @override
  String get typeBestMove => 'Meilleur coup';

  @override
  String get typeEndgame => 'Fin de partie';

  @override
  String get typeElementary => 'Élémentaire';

  @override
  String get undo => 'Annuler';

  @override
  String moveNumber(int n) {
    return 'Coup $n';
  }

  @override
  String estimateLine(String black, String white) {
    return 'Estimation : noir $black • blanc $white';
  }

  @override
  String get resetView => 'Recadrer la vue';

  @override
  String get dailyTitle => 'Puzzles du jour';

  @override
  String dailyStreak(int n) {
    return '$n jours d\'affilée';
  }

  @override
  String get settings => 'Réglages';

  @override
  String get makaIntro => 'Wouf ! Je suis Maka, ta tutrice de go.';

  @override
  String get makaIntroBody =>
      'Je t\'encourage pendant les problèmes et je te guide dans les tutoriels. Tu peux me cacher dans les réglages.';

  @override
  String get letsGo => 'C\'est parti !';

  @override
  String get welcome => 'Bienvenue !';

  @override
  String get howStrong => 'Quel est ton niveau au go ?';

  @override
  String get seedNote =>
      'Ceci ne fait qu\'amorcer ton classement, il s\'ajustera en jouant.';

  @override
  String get levelBeginner => 'Débutant (25k)';

  @override
  String get levelCasual => 'Occasionnel (15k)';

  @override
  String get levelIntermediate => 'Intermédiaire (8k)';

  @override
  String get levelStrong => 'Fort (2k)';

  @override
  String get levelDan => 'Joueur dan';

  @override
  String solvedCount(int solved, int total) {
    return '$solved/$total résolus';
  }

  @override
  String get fullBoard => 'Plateau entier';

  @override
  String get zoomRegion => 'Zoomer la zone';

  @override
  String get hint => 'Indice';

  @override
  String get hintHalves => 'Indice (gain divisé par deux)';

  @override
  String get giveUp => 'Abandonner';

  @override
  String get retry => 'Réessayer';

  @override
  String get retryNoRating => 'Réessayer (sans effet sur le classement)';

  @override
  String get undoOneStone => 'Annuler une pierre';

  @override
  String get showSolution => 'Voir la solution';

  @override
  String get nextMove => 'Coup suivant';

  @override
  String get hideNotes => 'Masquer les textes des problèmes';

  @override
  String get hideNotesHint => 'Chaque problème démarre avec son texte replié';

  @override
  String get puzzleText => 'Texte du problème';

  @override
  String get hereIsTheSolution => 'Voilà la solution';

  @override
  String get nextPuzzle => 'Problème suivant';

  @override
  String get lastOneTitle => 'C’était le dernier';

  @override
  String get stayHere => 'Rester ici';

  @override
  String get backToTheList => 'Retour à la liste';

  @override
  String get next => 'Suivant';

  @override
  String get blackToPlay => 'Noir joue';

  @override
  String get whiteToPlay => 'Blanc joue';

  @override
  String get solvedBang => 'Résolu !';

  @override
  String get solvedExplore => 'Résolu ! Explore ou continue';

  @override
  String get wrongExplore => 'Raté, explore ou réessaie';

  @override
  String get wrong => 'Raté';

  @override
  String get yourMove => 'À toi de jouer';

  @override
  String get training => 'Entraînement';

  @override
  String get ranked => 'Classé';

  @override
  String get trainingNoRating => 'Entraînement, sans classement';

  @override
  String get howToPlay => 'Comment veux-tu jouer ?';

  @override
  String get noPuzzleAvailable =>
      'Aucun problème autour de ton niveau pour l\'instant. Reviens quand les résolus seront de nouveau proposés !';

  @override
  String get sessionDone => 'Session terminée !';

  @override
  String ratingChange(String from, String to, String delta) {
    return 'Classement : $from → $to ($delta)';
  }

  @override
  String get playAgain => 'Rejouer';

  @override
  String get home => 'Accueil';

  @override
  String get favoritesOnly => 'Favoris seulement';

  @override
  String get filters => 'Filtres';

  @override
  String get sort => 'Trier';

  @override
  String get sortBestRated => 'Mieux notées';

  @override
  String get sortMostPopular => 'Plus populaires';

  @override
  String get sortEasiest => 'Plus faciles d\'abord';

  @override
  String get sortMostSolved => 'Plus résolues';

  @override
  String get filterLevel => 'Niveau (rang moyen)';

  @override
  String get filterCommunityRating => 'Note de la communauté';

  @override
  String get reset => 'Réinitialiser';

  @override
  String get searchCollections => 'Chercher une collection';

  @override
  String get noCollectionFound =>
      'Aucune collection ne correspond. Essaie un autre mot, ou moins de filtres.';

  @override
  String get noFavoriteYet =>
      'Aucun favori. Touche l\'étoile d\'une collection pour la garder ici.';

  @override
  String recommendedForYou(String rating) {
    return 'Recommandées pour toi • $rating';
  }

  @override
  String get allCollections => 'Toutes les collections';

  @override
  String collectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collections',
      one: '1 collection',
      zero: 'aucune collection',
    );
    return '$_temp0';
  }

  @override
  String get unsolvedOnly => 'Pas encore terminées';

  @override
  String puzzleCount(int count) {
    return '$count problèmes';
  }

  @override
  String get addToFavorites => 'Ajouter aux favoris';

  @override
  String get removeFromFavorites => 'Retirer des favoris';

  @override
  String get autoNext => 'Enchaîner en Partie rapide';

  @override
  String get autoNextHint =>
      'Passe au problème suivant sans attendre sur l\'écran de résultat';

  @override
  String get tapDirect => 'Pose directe des pierres';

  @override
  String get tapDirectHint => 'Un seul tap pose la pierre, sans confirmation';

  @override
  String get spacedRepetition => 'Répétition espacée';

  @override
  String get spacedRepetitionHint =>
      'Les problèmes résolus reviennent en Partie rapide après une semaine. Désactivé, un problème résolu ne revient jamais';

  @override
  String get showMaka => 'Afficher Maka';

  @override
  String get showMakaHint =>
      'La mascotte réagit à tes résultats et commente les tutoriels';

  @override
  String get language => 'Langue';

  @override
  String get languageHint =>
      'Toute l\'application, et les textes des problèmes sauf choix ci-dessous';

  @override
  String get puzzleTexts => 'Textes des problèmes';

  @override
  String get puzzleTextsHint =>
      'Commentaires et descriptions des auteurs. Les textes sans traduction restent dans leur langue d\'origine';

  @override
  String get sameAsApp => 'Comme l\'application';

  @override
  String get originalTexts => 'Originaux';

  @override
  String get systemLanguage => 'Système';

  @override
  String get theme => 'Thème';

  @override
  String get themeHint => 'Couleurs claires ou sombres de l\'application';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get exportProgress => 'Exporter la progression';

  @override
  String get exportProgressHint =>
      'Sauvegarde classement, progression et historique dans un fichier';

  @override
  String get importProgress => 'Importer la progression';

  @override
  String get importProgressHint => 'Remplace tout par un fichier de sauvegarde';

  @override
  String get backupSaved => 'Sauvegarde enregistrée';

  @override
  String exportFailed(String error) {
    return 'Échec de l\'export : $error';
  }

  @override
  String get importBackupTitle => 'Importer la sauvegarde ?';

  @override
  String get importBackupBody =>
      'Ton classement, ta progression et ton historique actuels seront REMPLACÉS par la sauvegarde. C\'est irréversible.';

  @override
  String get cancel => 'Annuler';

  @override
  String get importAction => 'Importer';

  @override
  String get backupImported => 'Sauvegarde importée';

  @override
  String get notABackup => 'Ce fichier n\'est pas une sauvegarde MakaGO';

  @override
  String importFailed(String error) {
    return 'Échec de l\'import : $error';
  }

  @override
  String get hidePuzzle => 'Masquer ce puzzle';

  @override
  String get unhidePuzzle => 'Réafficher ce puzzle';

  @override
  String get showHiddenPuzzles => 'Voir les puzzles masqués';

  @override
  String get hiddenPuzzles => 'Puzzles masqués';

  @override
  String hiddenPuzzlesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count puzzles retirés du Quick Play et des listes',
      one: '1 puzzle retiré du Quick Play et des listes',
      zero: 'Aucun',
    );
    return '$_temp0';
  }

  @override
  String get unhideAll => 'Tout réafficher';

  @override
  String get unhideAllTitle => 'Réafficher tous les puzzles masqués ?';

  @override
  String get unhideAllBody =>
      'Tous les puzzles masqués reviennent dans le Quick Play et dans les listes.';

  @override
  String get resetStats => 'Réinitialiser les statistiques';

  @override
  String get resetStatsHint =>
      'Efface l\'historique des essais et le classement, puis redemande ton niveau. Les problèmes résolus sont conservés';

  @override
  String get resetStatsTitle => 'Réinitialiser les statistiques ?';

  @override
  String get resetStatsBody =>
      'Tout l\'historique des essais et ton classement seront effacés, et tu choisiras à nouveau ton niveau. Les problèmes résolus sont conservés. C\'est irréversible.';

  @override
  String get statsResetDone => 'Statistiques réinitialisées';

  @override
  String get noGamesYet =>
      'Aucune partie pour l\'instant. Joue quelques problèmes et reviens !';

  @override
  String get ratingOverGames => 'Classement au fil des parties classées';

  @override
  String get attemptsCaption => 'essais';

  @override
  String get solvedCaption => 'résolus';

  @override
  String streakValue(int n) {
    return '${n}j';
  }

  @override
  String streakCaption(String best) {
    return 'jours actifs (record $best)';
  }

  @override
  String get medianSolve => 'temps médian';

  @override
  String get freeBoard => 'Plateau libre';

  @override
  String get boardSize => 'Taille du plateau';

  @override
  String get rules => 'Règles';

  @override
  String get rulesChinese => 'Chinoises (aire)';

  @override
  String get rulesJapanese => 'Japonaises (territoire)';

  @override
  String get komi => 'Komi';

  @override
  String get startGame => 'Commencer';

  @override
  String get pass => 'Passer';

  @override
  String get newGame => 'Nouvelle partie';

  @override
  String get blackPassed => 'Noir a passé';

  @override
  String get whitePassed => 'Blanc a passé';

  @override
  String get koForbidden => 'Ko, joue d\'abord ailleurs';

  @override
  String get suicideForbidden => 'Le suicide est interdit';

  @override
  String get markDeadHint =>
      'Partie finie. Touche les groupes morts pour les marquer.';

  @override
  String scoreLine(String black, String white) {
    return 'Noir $black • Blanc $white';
  }

  @override
  String blackWinsBy(String margin) {
    return 'Noir gagne de $margin';
  }

  @override
  String whiteWinsBy(String margin) {
    return 'Blanc gagne de $margin';
  }

  @override
  String get draw => 'Égalité';

  @override
  String get importPack => 'Importer un pack de langue';

  @override
  String get importPackHint =>
      'Un fichier makago-lang téléchargé depuis la page des releases';

  @override
  String get getMoreLanguages => 'Plus de langues';

  @override
  String get getMoreLanguagesHint =>
      'Ouvre la page des releases MakaGO dans le navigateur';

  @override
  String packImported(String lang) {
    return 'Pack de langue installé : $lang';
  }

  @override
  String get notAPack => 'Ce fichier n\'est pas un pack de langue MakaGO';

  @override
  String get packRemoved => 'Pack de langue retiré';

  @override
  String get languagePack => 'Pack de langue';

  @override
  String get removeAction => 'Retirer';

  @override
  String get showOriginal => 'Texte original';

  @override
  String get showTranslation => 'Voir la traduction';

  @override
  String get byLevel => 'Par niveau';

  @override
  String nSolved(int n) {
    return '$n résolus';
  }

  @override
  String get komiDown => 'Moins de komi';

  @override
  String get komiUp => 'Plus de komi';

  @override
  String get goalLifeAndDeath => 'Vie et mort : vivre, ou tuer.';

  @override
  String get goalTesuji => 'Tesuji : trouve le coup habile.';

  @override
  String get goalJoseki => 'Joseki : trouve le coup standard.';

  @override
  String get goalFuseki => 'Fuseki : trouve la bonne direction.';

  @override
  String get goalEndgame => 'Yose : trouve le plus gros point.';

  @override
  String get goalBestMove => 'Trouve le meilleur coup.';

  @override
  String get tapAgainToConfirm => 'Retape le même point pour confirmer';

  @override
  String get dailyOneTry => 'Un essai chacun, ton classement compte';

  @override
  String get leaveTitle => 'Quitter celui-là ?';

  @override
  String get leaveDailyBody =>
      'Il compte comme raté. Un essai par jour, tu ne pourras pas y revenir.';

  @override
  String get leaveRankedBody => 'Il compte comme raté et ton classement bouge.';

  @override
  String get leaveAction => 'Quitter';

  @override
  String get speedupTitle => 'Jouer plus vite ?';

  @override
  String get speedupBody =>
      'Deux réglages divisent les taps par deux : l\'app peut passer au problème suivant toute seule, et un seul tap peut poser la pierre sans confirmation. Tu peux les changer quand tu veux dans les réglages.';

  @override
  String get speedupEnable => 'Activer les deux';

  @override
  String get speedupKeep => 'Laisser comme ça';

  @override
  String get startHere => 'Commence ici';

  @override
  String get nothingSolvedYet =>
      'Rien de résolu pour l\'instant. Les courbes se remplissent au fur et à mesure.';

  @override
  String wrongWithDelta(String delta) {
    return 'Raté ($delta de classement)';
  }

  @override
  String solvedWithDelta(String delta) {
    return 'Résolu ! ($delta de classement)';
  }

  @override
  String get analyse => 'Analyser';

  @override
  String get aiDeadStones => 'Marquer les pierres mortes (IA)';

  @override
  String get analysisFailed => 'Le moteur d\'analyse s\'est arrêté';

  @override
  String get analysisDepth => 'Profondeur d\'analyse';

  @override
  String get analysisDepthHint =>
      'Plus profond lit mieux et prend plus de temps';

  @override
  String get depthFast => 'Rapide';

  @override
  String get depthNormal => 'Normale';

  @override
  String get depthDeep => 'Profonde';

  @override
  String get importNetwork => 'Importer le réseau d\'analyse';

  @override
  String get importNetworkHint =>
      'Un fichier réseau katago téléchargé depuis la page des releases';

  @override
  String get getNetwork => 'Obtenir le réseau d\'analyse';

  @override
  String get getNetworkHint =>
      'Ouvre la page des releases MakaGO dans le navigateur';

  @override
  String networkInstalled(String label) {
    return 'Réseau d\'analyse installé : $label';
  }

  @override
  String get notANetwork => 'Ce fichier n\'est pas un réseau d\'analyse MakaGO';

  @override
  String get networkRemoved => 'Réseau d\'analyse retiré';

  @override
  String get analysisNetwork => 'Réseau d\'analyse';

  @override
  String get networkMissingTitle => 'L\'analyse a besoin d\'un fichier réseau';

  @override
  String get networkMissingBody =>
      'Le moteur est dans l\'app, son réseau de neurones non. Télécharge-le une fois depuis la page des releases (3,7 Mo), puis importe-le ici ou ouvre-le avec MakaGO. L\'app ne télécharge jamais rien elle-même.';

  @override
  String get downloadAction => 'Télécharger';

  @override
  String get recommendedDepth => 'Profondeur recommandée';

  @override
  String get recommendedDepthHint =>
      'Chronomètre une analyse sur ce téléphone et choisit le cran';

  @override
  String depthRecommended(String label, String seconds) {
    return 'Profondeur d\'analyse réglée sur $label (${seconds}s)';
  }

  @override
  String get opponent => 'Adversaire';

  @override
  String get opponentHuman => 'Deux joueurs';

  @override
  String get yourColor => 'Ta couleur';

  @override
  String get colorBlack => 'Noir';

  @override
  String get colorWhite => 'Blanc';

  @override
  String get colorRandom => 'Hasard';

  @override
  String get makaStrength => 'Niveau de Maka';

  @override
  String makaAuto(String label) {
    return 'Auto ($label)';
  }

  @override
  String get friendlyGame => 'Partie amicale';

  @override
  String get friendlyGameHint => 'Maka n\'apprend rien de celle-ci';

  @override
  String get makaThinking => 'Maka réfléchit…';

  @override
  String get makaNotCounting =>
      'La partie ne comptera plus pour le niveau de Maka. Continuer ?';

  @override
  String get continueAction => 'Continuer';

  @override
  String get makaStartLine => 'À nous deux ! Je fais de mon mieux.';

  @override
  String get makaCaptureLine => 'Je t\'ai pris des pierres !';

  @override
  String get makaLostStonesLine => 'Aïe, bien vu…';

  @override
  String get makaWinLine => 'Je gagne celle-ci ! On remet ça ?';

  @override
  String get makaLossLine => 'Tu m\'as eue. Bien joué !';

  @override
  String get skipAction => 'Passer';

  @override
  String get freeIntroBoardTitle => 'Le plateau libre';

  @override
  String get freeIntroBoardBody =>
      'Un vrai goban pour jouer. Deux joueurs sur un téléphone, ou contre Maka. Deux passes terminent la partie, tu marques les pierres mortes et le score est compté.';

  @override
  String get freeIntroMakaTitle => 'Jouer contre Maka';

  @override
  String get freeIntroMakaBody =>
      'Maka démarre autour de ton niveau et s\'ajuste après chaque partie : elle descend quand elle gagne, monte quand elle perd. Tu peux aussi la bloquer sur un niveau fixe pour t\'entraîner.';

  @override
  String get freeIntroFriendlyTitle => 'Parties amicales';

  @override
  String get freeIntroFriendlyBody =>
      'Une partie amicale est juste pour le plaisir : Maka n\'en apprend rien. Dans une partie normale, utiliser l\'annulation ou l\'analyse l\'empêche aussi de compter, l\'app te demande d\'abord.';

  @override
  String get freeIntroAnalysisTitle => 'L\'analyse';

  @override
  String get freeIntroAnalysisBody =>
      'Le bouton Analyser montre qui mène et les meilleurs coups, sur n\'importe quelle partie. Il demande un petit fichier réseau, téléchargé une fois depuis la page des releases.';
}
