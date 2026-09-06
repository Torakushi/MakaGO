// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get quickPlay => 'Quick Play';

  @override
  String get collections => 'Collections';

  @override
  String get learn => 'Learn';

  @override
  String get stats => 'Stats';

  @override
  String get about => 'About';

  @override
  String get aboutCodeTitle => 'Code';

  @override
  String get aboutCodeBody =>
      'GPL-3.0-only, with the section 7(b) term above: a fork may be renamed, changed and sold, but it must keep saying where it came from.';

  @override
  String get aboutContentTitle => 'Tutorials, Maka and the icon';

  @override
  String get aboutContentBody =>
      'CC BY-NC-SA 4.0. Credit Torakushi, link back, keep the same licence, no commercial use.';

  @override
  String get aboutPuzzlesTitle => 'Puzzles from OGS';

  @override
  String get aboutPuzzlesBody =>
      'About 26000 puzzles were crawled once from online-go.com. They were written by OGS users, MakaGO claims no rights over them and just ships them so you can study offline. An author who wants a collection out can open an issue, it goes in the next release.';

  @override
  String get aboutThirdParty => 'Third party licences';

  @override
  String get lexicon => 'Go lexicon';

  @override
  String get searchTerms => 'Search terms';

  @override
  String get readMore => 'Read more';

  @override
  String get noTermFound => 'No term matches. Try another word.';

  @override
  String get tapToTry => 'Tap the board to try it';

  @override
  String get tryDone => 'That is the idea';

  @override
  String get gobanTheme => 'Board';

  @override
  String get gobanThemeHint =>
      'The goban colours, independent from the app theme';

  @override
  String get gobanKaya => 'Light kaya';

  @override
  String get gobanWalnut => 'Dark walnut';

  @override
  String get gobanSlate => 'Slate';

  @override
  String get display => 'Display';

  @override
  String get solvedPerDay => 'Solved per day, last two weeks';

  @override
  String get filterType => 'Type';

  @override
  String get typeLifeAndDeath => 'Life and death';

  @override
  String get typeTesuji => 'Tesuji';

  @override
  String get typeJoseki => 'Joseki';

  @override
  String get typeFuseki => 'Fuseki';

  @override
  String get typeBestMove => 'Best move';

  @override
  String get typeEndgame => 'Endgame';

  @override
  String get typeElementary => 'Elementary';

  @override
  String get undo => 'Undo';

  @override
  String moveNumber(int n) {
    return 'Move $n';
  }

  @override
  String estimateLine(String black, String white) {
    return 'Estimate: black $black • white $white';
  }

  @override
  String get resetView => 'Reset view';

  @override
  String get dailyTitle => 'Daily puzzles';

  @override
  String dailyStreak(int n) {
    return '$n days in a row';
  }

  @override
  String get settings => 'Settings';

  @override
  String get makaIntro => 'Woof! I\'m Maka, your Go tutor.';

  @override
  String get makaIntroBody =>
      'I\'ll cheer for you while you solve puzzles and guide you through the tutorials. You can hide me in the settings.';

  @override
  String get letsGo => 'Let\'s go!';

  @override
  String get welcome => 'Welcome!';

  @override
  String get howStrong => 'How strong are you at Go?';

  @override
  String get seedNote =>
      'This only seeds your rating, it will adjust as you play.';

  @override
  String get levelBeginner => 'Beginner (25k)';

  @override
  String get levelCasual => 'Casual (15k)';

  @override
  String get levelIntermediate => 'Intermediate (8k)';

  @override
  String get levelStrong => 'Strong (2k)';

  @override
  String get levelDan => 'Dan player';

  @override
  String solvedCount(int solved, int total) {
    return '$solved/$total solved';
  }

  @override
  String get fullBoard => 'Full board';

  @override
  String get zoomRegion => 'Zoom region';

  @override
  String get hint => 'Hint';

  @override
  String get hintHalves => 'Hint (halves the gain)';

  @override
  String get giveUp => 'Give up';

  @override
  String get retry => 'Retry';

  @override
  String get retryNoRating => 'Retry (no rating change)';

  @override
  String get undoOneStone => 'Undo one stone';

  @override
  String get showSolution => 'Show solution';

  @override
  String get nextMove => 'Next move';

  @override
  String get hideNotes => 'Hide puzzle texts';

  @override
  String get hideNotesHint => 'Start every puzzle with its text folded';

  @override
  String get puzzleText => 'Puzzle text';

  @override
  String get hereIsTheSolution => 'Here is the solution';

  @override
  String get nextPuzzle => 'Next puzzle';

  @override
  String get lastOneTitle => 'That was the last one';

  @override
  String get stayHere => 'Stay here';

  @override
  String get backToTheList => 'Back to the list';

  @override
  String get next => 'Next';

  @override
  String get blackToPlay => 'Black to play';

  @override
  String get whiteToPlay => 'White to play';

  @override
  String get solvedBang => 'Solved!';

  @override
  String get solvedExplore => 'Solved! Explore or move on';

  @override
  String get wrongExplore => 'Wrong, explore or retry';

  @override
  String get wrong => 'Wrong';

  @override
  String get yourMove => 'Your move';

  @override
  String get training => 'Training';

  @override
  String get ranked => 'Ranked';

  @override
  String get trainingNoRating => 'Training, no rating';

  @override
  String get howToPlay => 'How do you want to play?';

  @override
  String get noPuzzleAvailable =>
      'No puzzle available around your level right now. Come back after the solved ones cool down!';

  @override
  String get sessionDone => 'Session done!';

  @override
  String ratingChange(String from, String to, String delta) {
    return 'Rating: $from → $to ($delta)';
  }

  @override
  String get playAgain => 'Play again';

  @override
  String get home => 'Home';

  @override
  String get favoritesOnly => 'Favorites only';

  @override
  String get filters => 'Filters';

  @override
  String get sort => 'Sort';

  @override
  String get sortBestRated => 'Best rated';

  @override
  String get sortMostPopular => 'Most popular';

  @override
  String get sortEasiest => 'Easiest first';

  @override
  String get sortMostSolved => 'Most solved';

  @override
  String get filterLevel => 'Level (average rank)';

  @override
  String get filterCommunityRating => 'Community rating';

  @override
  String get reset => 'Reset';

  @override
  String get searchCollections => 'Search collections';

  @override
  String get noCollectionFound =>
      'No collection matches. Try another word, or fewer filters.';

  @override
  String get noFavoriteYet =>
      'No favorite yet. Tap the star on a collection to keep it here.';

  @override
  String recommendedForYou(String rating) {
    return 'Recommended for you • $rating';
  }

  @override
  String get allCollections => 'All collections';

  @override
  String collectionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count collections',
      one: '1 collection',
      zero: 'no collection',
    );
    return '$_temp0';
  }

  @override
  String get unsolvedOnly => 'Not finished yet';

  @override
  String puzzleCount(int count) {
    return '$count puzzles';
  }

  @override
  String get addToFavorites => 'Add to favorites';

  @override
  String get removeFromFavorites => 'Remove from favorites';

  @override
  String get autoNext => 'Auto next in Quick Play';

  @override
  String get autoNextHint =>
      'Go to the next puzzle without waiting on the result screen';

  @override
  String get tapDirect => 'Direct stone placement';

  @override
  String get tapDirectHint => 'One tap plays the stone, no confirmation tap';

  @override
  String get spacedRepetition => 'Spaced repetition';

  @override
  String get spacedRepetitionHint =>
      'Solved puzzles come back in Quick Play after a week. Off means a solved puzzle never comes back';

  @override
  String get showMaka => 'Show Maka';

  @override
  String get showMakaHint =>
      'The mascot reacts to your results and comments the tutorials';

  @override
  String get language => 'Language';

  @override
  String get languageHint => 'The whole app, and puzzle texts unless set below';

  @override
  String get puzzleTexts => 'Puzzle texts';

  @override
  String get puzzleTextsHint =>
      'Comments and descriptions from puzzle authors. Untranslated texts keep their original language';

  @override
  String get sameAsApp => 'Same as app';

  @override
  String get originalTexts => 'Original';

  @override
  String get systemLanguage => 'System';

  @override
  String get theme => 'Theme';

  @override
  String get themeHint => 'Light or dark colours for the app';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get exportProgress => 'Export progress';

  @override
  String get exportProgressHint =>
      'Saves rating, progress and history to a backup file';

  @override
  String get importProgress => 'Import progress';

  @override
  String get importProgressHint => 'Replaces everything with a backup file';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get importBackupTitle => 'Import backup?';

  @override
  String get importBackupBody =>
      'Your current rating, progress and history will be REPLACED by the backup. This cannot be undone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get importAction => 'Import';

  @override
  String get backupImported => 'Backup imported';

  @override
  String get notABackup => 'This file is not a MakaGO backup';

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get hidePuzzle => 'Hide this puzzle';

  @override
  String get unhidePuzzle => 'Show this puzzle again';

  @override
  String get showHiddenPuzzles => 'Show the hidden puzzles';

  @override
  String get hiddenPuzzles => 'Hidden puzzles';

  @override
  String hiddenPuzzlesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count puzzles out of Quick Play and the lists',
      one: '1 puzzle out of Quick Play and the lists',
      zero: 'None',
    );
    return '$_temp0';
  }

  @override
  String get unhideAll => 'Show them again';

  @override
  String get unhideAllTitle => 'Show all hidden puzzles again?';

  @override
  String get unhideAllBody =>
      'Every hidden puzzle comes back in Quick Play and in the lists.';

  @override
  String get resetStats => 'Reset statistics';

  @override
  String get resetStatsHint =>
      'Clears the attempts history and the rating, then asks your level again. Solved puzzles are kept';

  @override
  String get resetStatsTitle => 'Reset statistics?';

  @override
  String get resetStatsBody =>
      'The whole attempts history and your rating will be deleted, and you will pick your level again. Solved puzzles are kept. This cannot be undone.';

  @override
  String get statsResetDone => 'Statistics reset';

  @override
  String get noGamesYet => 'No games yet. Play some puzzles and come back!';

  @override
  String get ratingOverGames => 'Rating over ranked games';

  @override
  String get attemptsCaption => 'attempts';

  @override
  String get solvedCaption => 'solved';

  @override
  String streakValue(int n) {
    return '${n}d';
  }

  @override
  String streakCaption(String best) {
    return 'active days (best $best)';
  }

  @override
  String get medianSolve => 'median solve';

  @override
  String get freeBoard => 'Free board';

  @override
  String get boardSize => 'Board size';

  @override
  String get rules => 'Rules';

  @override
  String get rulesChinese => 'Chinese (area)';

  @override
  String get rulesJapanese => 'Japanese (territory)';

  @override
  String get komi => 'Komi';

  @override
  String get startGame => 'Start';

  @override
  String get pass => 'Pass';

  @override
  String get newGame => 'New game';

  @override
  String get blackPassed => 'Black passed';

  @override
  String get whitePassed => 'White passed';

  @override
  String get koForbidden => 'Ko, play elsewhere first';

  @override
  String get suicideForbidden => 'Suicide is not allowed';

  @override
  String get markDeadHint => 'Game over. Tap groups to mark them dead.';

  @override
  String scoreLine(String black, String white) {
    return 'Black $black • White $white';
  }

  @override
  String blackWinsBy(String margin) {
    return 'Black wins by $margin';
  }

  @override
  String whiteWinsBy(String margin) {
    return 'White wins by $margin';
  }

  @override
  String get draw => 'Draw';

  @override
  String get importPack => 'Import language pack';

  @override
  String get importPackHint =>
      'A makago-lang file downloaded from the releases page';

  @override
  String get getMoreLanguages => 'Get more languages';

  @override
  String get getMoreLanguagesHint =>
      'Opens the MakaGO releases page in the browser';

  @override
  String packImported(String lang) {
    return 'Language pack installed: $lang';
  }

  @override
  String get notAPack => 'This file is not a MakaGO language pack';

  @override
  String get packRemoved => 'Language pack removed';

  @override
  String get languagePack => 'Language pack';

  @override
  String get removeAction => 'Remove';

  @override
  String get showOriginal => 'Show original text';

  @override
  String get showTranslation => 'Show translation';

  @override
  String get byLevel => 'By level';

  @override
  String nSolved(int n) {
    return '$n solved';
  }

  @override
  String get komiDown => 'Less komi';

  @override
  String get komiUp => 'More komi';

  @override
  String get goalLifeAndDeath => 'Life and death: live, or kill.';

  @override
  String get goalTesuji => 'Tesuji: find the clever move.';

  @override
  String get goalJoseki => 'Joseki: find the standard move.';

  @override
  String get goalFuseki => 'Fuseki: find the best direction.';

  @override
  String get goalEndgame => 'Endgame: find the biggest point.';

  @override
  String get goalBestMove => 'Find the best move.';

  @override
  String get tapAgainToConfirm => 'Tap the same point again to confirm';

  @override
  String get dailyOneTry => 'One try each, your rating counts';

  @override
  String get leaveTitle => 'Leave this one?';

  @override
  String get leaveDailyBody =>
      'It counts as failed. One try a day, so you cannot come back to it.';

  @override
  String get leaveRankedBody => 'It counts as failed and your rating moves.';

  @override
  String get leaveAction => 'Leave';

  @override
  String get speedupTitle => 'Play faster?';

  @override
  String get speedupBody =>
      'Two settings cut the taps in half: the app can go to the next puzzle on its own, and one tap can play the stone with no confirmation. You can change them any time in the settings.';

  @override
  String get speedupEnable => 'Turn both on';

  @override
  String get speedupKeep => 'Keep as is';

  @override
  String get startHere => 'Start here';

  @override
  String get nothingSolvedYet =>
      'Nothing solved yet. The charts fill in as you solve.';

  @override
  String wrongWithDelta(String delta) {
    return 'Wrong ($delta rating)';
  }

  @override
  String solvedWithDelta(String delta) {
    return 'Solved! ($delta rating)';
  }

  @override
  String get analyse => 'Analyse';

  @override
  String get aiDeadStones => 'Mark dead stones (AI)';

  @override
  String get analysisFailed => 'The analysis engine stopped';

  @override
  String get analysisDepth => 'Analysis depth';

  @override
  String get analysisDepthHint => 'Deeper reads better and takes longer';

  @override
  String get depthFast => 'Fast';

  @override
  String get depthNormal => 'Normal';

  @override
  String get depthDeep => 'Deep';

  @override
  String get importNetwork => 'Import the analysis network';

  @override
  String get importNetworkHint =>
      'A katago network file downloaded from the releases page';

  @override
  String get getNetwork => 'Get the analysis network';

  @override
  String get getNetworkHint => 'Opens the MakaGO releases page in the browser';

  @override
  String networkInstalled(String label) {
    return 'Analysis network installed: $label';
  }

  @override
  String get notANetwork => 'This file is not a MakaGO analysis network';

  @override
  String get networkRemoved => 'Analysis network removed';

  @override
  String get analysisNetwork => 'Analysis network';

  @override
  String get networkMissingTitle => 'Analysis needs a network file';

  @override
  String get networkMissingBody =>
      'The engine ships with the app, its neural network does not. Download it once from the releases page (3.7 MB), then import it here or open it with MakaGO. The app never downloads anything itself.';

  @override
  String get downloadAction => 'Download';

  @override
  String get recommendedDepth => 'Recommended depth';

  @override
  String get recommendedDepthHint =>
      'Times one analysis on this phone and picks the level';

  @override
  String depthRecommended(String label, String seconds) {
    return 'Analysis depth set to $label (${seconds}s)';
  }

  @override
  String get opponent => 'Opponent';

  @override
  String get opponentHuman => 'Two players';

  @override
  String get yourColor => 'Your colour';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorWhite => 'White';

  @override
  String get colorRandom => 'Random';

  @override
  String get makaStrength => 'Maka\'s level';

  @override
  String makaAuto(String label) {
    return 'Auto ($label)';
  }

  @override
  String get friendlyGame => 'Friendly game';

  @override
  String get friendlyGameHint => 'Maka learns nothing from this one';

  @override
  String get makaThinking => 'Maka is thinking…';

  @override
  String get makaNotCounting =>
      'The game will no longer count for Maka\'s level. Continue?';

  @override
  String get continueAction => 'Continue';

  @override
  String get makaStartLine => 'Let\'s play! I\'ll do my best.';

  @override
  String get makaCaptureLine => 'Got some of your stones!';

  @override
  String get makaLostStonesLine => 'Ouch, well spotted…';

  @override
  String get makaWinLine => 'I win this one! Rematch?';

  @override
  String get makaLossLine => 'You got me. Well played!';

  @override
  String get skipAction => 'Skip';

  @override
  String get freeIntroBoardTitle => 'The free board';

  @override
  String get freeIntroBoardBody =>
      'A real goban to play on. Two players on one phone, or against Maka. Two passes end the game, then you mark the dead stones and the score is counted.';

  @override
  String get freeIntroMakaTitle => 'Playing Maka';

  @override
  String get freeIntroMakaBody =>
      'Maka starts around your level and adjusts after every game: she steps down when she wins, up when she loses. You can also lock her on a fixed level to train against.';

  @override
  String get freeIntroFriendlyTitle => 'Friendly games';

  @override
  String get freeIntroFriendlyBody =>
      'A friendly game is just for fun: Maka learns nothing from it. In a normal game, using undo or the analysis also stops it from counting, the app asks you first.';

  @override
  String get freeIntroAnalysisTitle => 'Analysis';

  @override
  String get freeIntroAnalysisBody =>
      'The Analyse button shows who leads and the best moves, on any game. It needs a small network file, downloaded once from the releases page.';
}
