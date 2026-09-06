import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @quickPlay.
  ///
  /// In en, this message translates to:
  /// **'Quick Play'**
  String get quickPlay;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @learn.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get learn;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get aboutCodeTitle;

  /// No description provided for @aboutCodeBody.
  ///
  /// In en, this message translates to:
  /// **'GPL-3.0-only, with the section 7(b) term above: a fork may be renamed, changed and sold, but it must keep saying where it came from.'**
  String get aboutCodeBody;

  /// No description provided for @aboutContentTitle.
  ///
  /// In en, this message translates to:
  /// **'Tutorials, Maka and the icon'**
  String get aboutContentTitle;

  /// No description provided for @aboutContentBody.
  ///
  /// In en, this message translates to:
  /// **'CC BY-NC-SA 4.0. Credit Torakushi, link back, keep the same licence, no commercial use.'**
  String get aboutContentBody;

  /// No description provided for @aboutPuzzlesTitle.
  ///
  /// In en, this message translates to:
  /// **'Puzzles from OGS'**
  String get aboutPuzzlesTitle;

  /// No description provided for @aboutPuzzlesBody.
  ///
  /// In en, this message translates to:
  /// **'About 26000 puzzles were crawled once from online-go.com. They were written by OGS users, MakaGO claims no rights over them and just ships them so you can study offline. An author who wants a collection out can open an issue, it goes in the next release.'**
  String get aboutPuzzlesBody;

  /// No description provided for @aboutThirdParty.
  ///
  /// In en, this message translates to:
  /// **'Third party licences'**
  String get aboutThirdParty;

  /// No description provided for @lexicon.
  ///
  /// In en, this message translates to:
  /// **'Go lexicon'**
  String get lexicon;

  /// No description provided for @searchTerms.
  ///
  /// In en, this message translates to:
  /// **'Search terms'**
  String get searchTerms;

  /// No description provided for @readMore.
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get readMore;

  /// No description provided for @noTermFound.
  ///
  /// In en, this message translates to:
  /// **'No term matches. Try another word.'**
  String get noTermFound;

  /// No description provided for @tapToTry.
  ///
  /// In en, this message translates to:
  /// **'Tap the board to try it'**
  String get tapToTry;

  /// No description provided for @tryDone.
  ///
  /// In en, this message translates to:
  /// **'That is the idea'**
  String get tryDone;

  /// No description provided for @gobanTheme.
  ///
  /// In en, this message translates to:
  /// **'Board'**
  String get gobanTheme;

  /// No description provided for @gobanThemeHint.
  ///
  /// In en, this message translates to:
  /// **'The goban colours, independent from the app theme'**
  String get gobanThemeHint;

  /// No description provided for @gobanKaya.
  ///
  /// In en, this message translates to:
  /// **'Light kaya'**
  String get gobanKaya;

  /// No description provided for @gobanWalnut.
  ///
  /// In en, this message translates to:
  /// **'Dark walnut'**
  String get gobanWalnut;

  /// No description provided for @gobanSlate.
  ///
  /// In en, this message translates to:
  /// **'Slate'**
  String get gobanSlate;

  /// No description provided for @display.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get display;

  /// No description provided for @solvedPerDay.
  ///
  /// In en, this message translates to:
  /// **'Solved per day, last two weeks'**
  String get solvedPerDay;

  /// No description provided for @filterType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get filterType;

  /// No description provided for @typeLifeAndDeath.
  ///
  /// In en, this message translates to:
  /// **'Life and death'**
  String get typeLifeAndDeath;

  /// No description provided for @typeTesuji.
  ///
  /// In en, this message translates to:
  /// **'Tesuji'**
  String get typeTesuji;

  /// No description provided for @typeJoseki.
  ///
  /// In en, this message translates to:
  /// **'Joseki'**
  String get typeJoseki;

  /// No description provided for @typeFuseki.
  ///
  /// In en, this message translates to:
  /// **'Fuseki'**
  String get typeFuseki;

  /// No description provided for @typeBestMove.
  ///
  /// In en, this message translates to:
  /// **'Best move'**
  String get typeBestMove;

  /// No description provided for @typeEndgame.
  ///
  /// In en, this message translates to:
  /// **'Endgame'**
  String get typeEndgame;

  /// No description provided for @typeElementary.
  ///
  /// In en, this message translates to:
  /// **'Elementary'**
  String get typeElementary;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @moveNumber.
  ///
  /// In en, this message translates to:
  /// **'Move {n}'**
  String moveNumber(int n);

  /// No description provided for @estimateLine.
  ///
  /// In en, this message translates to:
  /// **'Estimate: black {black} • white {white}'**
  String estimateLine(String black, String white);

  /// No description provided for @resetView.
  ///
  /// In en, this message translates to:
  /// **'Reset view'**
  String get resetView;

  /// No description provided for @dailyTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily puzzles'**
  String get dailyTitle;

  /// No description provided for @dailyStreak.
  ///
  /// In en, this message translates to:
  /// **'{n} days in a row'**
  String dailyStreak(int n);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @makaIntro.
  ///
  /// In en, this message translates to:
  /// **'Woof! I\'m Maka, your Go tutor.'**
  String get makaIntro;

  /// No description provided for @makaIntroBody.
  ///
  /// In en, this message translates to:
  /// **'I\'ll cheer for you while you solve puzzles and guide you through the tutorials. You can hide me in the settings.'**
  String get makaIntroBody;

  /// No description provided for @letsGo.
  ///
  /// In en, this message translates to:
  /// **'Let\'s go!'**
  String get letsGo;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get welcome;

  /// No description provided for @howStrong.
  ///
  /// In en, this message translates to:
  /// **'How strong are you at Go?'**
  String get howStrong;

  /// No description provided for @seedNote.
  ///
  /// In en, this message translates to:
  /// **'This only seeds your rating, it will adjust as you play.'**
  String get seedNote;

  /// No description provided for @levelBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner (25k)'**
  String get levelBeginner;

  /// No description provided for @levelCasual.
  ///
  /// In en, this message translates to:
  /// **'Casual (15k)'**
  String get levelCasual;

  /// No description provided for @levelIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate (8k)'**
  String get levelIntermediate;

  /// No description provided for @levelStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong (2k)'**
  String get levelStrong;

  /// No description provided for @levelDan.
  ///
  /// In en, this message translates to:
  /// **'Dan player'**
  String get levelDan;

  /// No description provided for @solvedCount.
  ///
  /// In en, this message translates to:
  /// **'{solved}/{total} solved'**
  String solvedCount(int solved, int total);

  /// No description provided for @fullBoard.
  ///
  /// In en, this message translates to:
  /// **'Full board'**
  String get fullBoard;

  /// No description provided for @zoomRegion.
  ///
  /// In en, this message translates to:
  /// **'Zoom region'**
  String get zoomRegion;

  /// No description provided for @hint.
  ///
  /// In en, this message translates to:
  /// **'Hint'**
  String get hint;

  /// No description provided for @hintHalves.
  ///
  /// In en, this message translates to:
  /// **'Hint (halves the gain)'**
  String get hintHalves;

  /// No description provided for @giveUp.
  ///
  /// In en, this message translates to:
  /// **'Give up'**
  String get giveUp;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @retryNoRating.
  ///
  /// In en, this message translates to:
  /// **'Retry (no rating change)'**
  String get retryNoRating;

  /// No description provided for @undoOneStone.
  ///
  /// In en, this message translates to:
  /// **'Undo one stone'**
  String get undoOneStone;

  /// No description provided for @showSolution.
  ///
  /// In en, this message translates to:
  /// **'Show solution'**
  String get showSolution;

  /// No description provided for @nextMove.
  ///
  /// In en, this message translates to:
  /// **'Next move'**
  String get nextMove;

  /// No description provided for @hideNotes.
  ///
  /// In en, this message translates to:
  /// **'Hide puzzle texts'**
  String get hideNotes;

  /// No description provided for @hideNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Start every puzzle with its text folded'**
  String get hideNotesHint;

  /// No description provided for @puzzleText.
  ///
  /// In en, this message translates to:
  /// **'Puzzle text'**
  String get puzzleText;

  /// No description provided for @hereIsTheSolution.
  ///
  /// In en, this message translates to:
  /// **'Here is the solution'**
  String get hereIsTheSolution;

  /// No description provided for @nextPuzzle.
  ///
  /// In en, this message translates to:
  /// **'Next puzzle'**
  String get nextPuzzle;

  /// No description provided for @lastOneTitle.
  ///
  /// In en, this message translates to:
  /// **'That was the last one'**
  String get lastOneTitle;

  /// No description provided for @stayHere.
  ///
  /// In en, this message translates to:
  /// **'Stay here'**
  String get stayHere;

  /// No description provided for @backToTheList.
  ///
  /// In en, this message translates to:
  /// **'Back to the list'**
  String get backToTheList;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @blackToPlay.
  ///
  /// In en, this message translates to:
  /// **'Black to play'**
  String get blackToPlay;

  /// No description provided for @whiteToPlay.
  ///
  /// In en, this message translates to:
  /// **'White to play'**
  String get whiteToPlay;

  /// No description provided for @solvedBang.
  ///
  /// In en, this message translates to:
  /// **'Solved!'**
  String get solvedBang;

  /// No description provided for @solvedExplore.
  ///
  /// In en, this message translates to:
  /// **'Solved! Explore or move on'**
  String get solvedExplore;

  /// No description provided for @wrongExplore.
  ///
  /// In en, this message translates to:
  /// **'Wrong, explore or retry'**
  String get wrongExplore;

  /// No description provided for @wrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong'**
  String get wrong;

  /// No description provided for @yourMove.
  ///
  /// In en, this message translates to:
  /// **'Your move'**
  String get yourMove;

  /// No description provided for @training.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get training;

  /// No description provided for @ranked.
  ///
  /// In en, this message translates to:
  /// **'Ranked'**
  String get ranked;

  /// No description provided for @trainingNoRating.
  ///
  /// In en, this message translates to:
  /// **'Training, no rating'**
  String get trainingNoRating;

  /// No description provided for @howToPlay.
  ///
  /// In en, this message translates to:
  /// **'How do you want to play?'**
  String get howToPlay;

  /// No description provided for @noPuzzleAvailable.
  ///
  /// In en, this message translates to:
  /// **'No puzzle available around your level right now. Come back after the solved ones cool down!'**
  String get noPuzzleAvailable;

  /// No description provided for @sessionDone.
  ///
  /// In en, this message translates to:
  /// **'Session done!'**
  String get sessionDone;

  /// No description provided for @ratingChange.
  ///
  /// In en, this message translates to:
  /// **'Rating: {from} → {to} ({delta})'**
  String ratingChange(String from, String to, String delta);

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get playAgain;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @favoritesOnly.
  ///
  /// In en, this message translates to:
  /// **'Favorites only'**
  String get favoritesOnly;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @sortBestRated.
  ///
  /// In en, this message translates to:
  /// **'Best rated'**
  String get sortBestRated;

  /// No description provided for @sortMostPopular.
  ///
  /// In en, this message translates to:
  /// **'Most popular'**
  String get sortMostPopular;

  /// No description provided for @sortEasiest.
  ///
  /// In en, this message translates to:
  /// **'Easiest first'**
  String get sortEasiest;

  /// No description provided for @sortMostSolved.
  ///
  /// In en, this message translates to:
  /// **'Most solved'**
  String get sortMostSolved;

  /// No description provided for @filterLevel.
  ///
  /// In en, this message translates to:
  /// **'Level (average rank)'**
  String get filterLevel;

  /// No description provided for @filterCommunityRating.
  ///
  /// In en, this message translates to:
  /// **'Community rating'**
  String get filterCommunityRating;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @searchCollections.
  ///
  /// In en, this message translates to:
  /// **'Search collections'**
  String get searchCollections;

  /// No description provided for @noCollectionFound.
  ///
  /// In en, this message translates to:
  /// **'No collection matches. Try another word, or fewer filters.'**
  String get noCollectionFound;

  /// No description provided for @noFavoriteYet.
  ///
  /// In en, this message translates to:
  /// **'No favorite yet. Tap the star on a collection to keep it here.'**
  String get noFavoriteYet;

  /// No description provided for @recommendedForYou.
  ///
  /// In en, this message translates to:
  /// **'Recommended for you • {rating}'**
  String recommendedForYou(String rating);

  /// No description provided for @allCollections.
  ///
  /// In en, this message translates to:
  /// **'All collections'**
  String get allCollections;

  /// No description provided for @collectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no collection} =1{1 collection} other{{count} collections}}'**
  String collectionCount(int count);

  /// No description provided for @unsolvedOnly.
  ///
  /// In en, this message translates to:
  /// **'Not finished yet'**
  String get unsolvedOnly;

  /// No description provided for @puzzleCount.
  ///
  /// In en, this message translates to:
  /// **'{count} puzzles'**
  String puzzleCount(int count);

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @autoNext.
  ///
  /// In en, this message translates to:
  /// **'Auto next in Quick Play'**
  String get autoNext;

  /// No description provided for @autoNextHint.
  ///
  /// In en, this message translates to:
  /// **'Go to the next puzzle without waiting on the result screen'**
  String get autoNextHint;

  /// No description provided for @tapDirect.
  ///
  /// In en, this message translates to:
  /// **'Direct stone placement'**
  String get tapDirect;

  /// No description provided for @tapDirectHint.
  ///
  /// In en, this message translates to:
  /// **'One tap plays the stone, no confirmation tap'**
  String get tapDirectHint;

  /// No description provided for @spacedRepetition.
  ///
  /// In en, this message translates to:
  /// **'Spaced repetition'**
  String get spacedRepetition;

  /// No description provided for @spacedRepetitionHint.
  ///
  /// In en, this message translates to:
  /// **'Solved puzzles come back in Quick Play after a week. Off means a solved puzzle never comes back'**
  String get spacedRepetitionHint;

  /// No description provided for @showMaka.
  ///
  /// In en, this message translates to:
  /// **'Show Maka'**
  String get showMaka;

  /// No description provided for @showMakaHint.
  ///
  /// In en, this message translates to:
  /// **'The mascot reacts to your results and comments the tutorials'**
  String get showMakaHint;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageHint.
  ///
  /// In en, this message translates to:
  /// **'The whole app, and puzzle texts unless set below'**
  String get languageHint;

  /// No description provided for @puzzleTexts.
  ///
  /// In en, this message translates to:
  /// **'Puzzle texts'**
  String get puzzleTexts;

  /// No description provided for @puzzleTextsHint.
  ///
  /// In en, this message translates to:
  /// **'Comments and descriptions from puzzle authors. Untranslated texts keep their original language'**
  String get puzzleTextsHint;

  /// No description provided for @sameAsApp.
  ///
  /// In en, this message translates to:
  /// **'Same as app'**
  String get sameAsApp;

  /// No description provided for @originalTexts.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get originalTexts;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemLanguage;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeHint.
  ///
  /// In en, this message translates to:
  /// **'Light or dark colours for the app'**
  String get themeHint;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @exportProgress.
  ///
  /// In en, this message translates to:
  /// **'Export progress'**
  String get exportProgress;

  /// No description provided for @exportProgressHint.
  ///
  /// In en, this message translates to:
  /// **'Saves rating, progress and history to a backup file'**
  String get exportProgressHint;

  /// No description provided for @importProgress.
  ///
  /// In en, this message translates to:
  /// **'Import progress'**
  String get importProgress;

  /// No description provided for @importProgressHint.
  ///
  /// In en, this message translates to:
  /// **'Replaces everything with a backup file'**
  String get importProgressHint;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @importBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Import backup?'**
  String get importBackupTitle;

  /// No description provided for @importBackupBody.
  ///
  /// In en, this message translates to:
  /// **'Your current rating, progress and history will be REPLACED by the backup. This cannot be undone.'**
  String get importBackupBody;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @importAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get importAction;

  /// No description provided for @backupImported.
  ///
  /// In en, this message translates to:
  /// **'Backup imported'**
  String get backupImported;

  /// No description provided for @notABackup.
  ///
  /// In en, this message translates to:
  /// **'This file is not a MakaGO backup'**
  String get notABackup;

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// No description provided for @hidePuzzle.
  ///
  /// In en, this message translates to:
  /// **'Hide this puzzle'**
  String get hidePuzzle;

  /// No description provided for @unhidePuzzle.
  ///
  /// In en, this message translates to:
  /// **'Show this puzzle again'**
  String get unhidePuzzle;

  /// No description provided for @showHiddenPuzzles.
  ///
  /// In en, this message translates to:
  /// **'Show the hidden puzzles'**
  String get showHiddenPuzzles;

  /// No description provided for @hiddenPuzzles.
  ///
  /// In en, this message translates to:
  /// **'Hidden puzzles'**
  String get hiddenPuzzles;

  /// No description provided for @hiddenPuzzlesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{None} one{1 puzzle out of Quick Play and the lists} other{{count} puzzles out of Quick Play and the lists}}'**
  String hiddenPuzzlesCount(int count);

  /// No description provided for @unhideAll.
  ///
  /// In en, this message translates to:
  /// **'Show them again'**
  String get unhideAll;

  /// No description provided for @unhideAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Show all hidden puzzles again?'**
  String get unhideAllTitle;

  /// No description provided for @unhideAllBody.
  ///
  /// In en, this message translates to:
  /// **'Every hidden puzzle comes back in Quick Play and in the lists.'**
  String get unhideAllBody;

  /// No description provided for @resetStats.
  ///
  /// In en, this message translates to:
  /// **'Reset statistics'**
  String get resetStats;

  /// No description provided for @resetStatsHint.
  ///
  /// In en, this message translates to:
  /// **'Clears the attempts history and the rating, then asks your level again. Solved puzzles are kept'**
  String get resetStatsHint;

  /// No description provided for @resetStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset statistics?'**
  String get resetStatsTitle;

  /// No description provided for @resetStatsBody.
  ///
  /// In en, this message translates to:
  /// **'The whole attempts history and your rating will be deleted, and you will pick your level again. Solved puzzles are kept. This cannot be undone.'**
  String get resetStatsBody;

  /// No description provided for @statsResetDone.
  ///
  /// In en, this message translates to:
  /// **'Statistics reset'**
  String get statsResetDone;

  /// No description provided for @noGamesYet.
  ///
  /// In en, this message translates to:
  /// **'No games yet. Play some puzzles and come back!'**
  String get noGamesYet;

  /// No description provided for @ratingOverGames.
  ///
  /// In en, this message translates to:
  /// **'Rating over ranked games'**
  String get ratingOverGames;

  /// No description provided for @attemptsCaption.
  ///
  /// In en, this message translates to:
  /// **'attempts'**
  String get attemptsCaption;

  /// No description provided for @solvedCaption.
  ///
  /// In en, this message translates to:
  /// **'solved'**
  String get solvedCaption;

  /// No description provided for @streakValue.
  ///
  /// In en, this message translates to:
  /// **'{n}d'**
  String streakValue(int n);

  /// No description provided for @streakCaption.
  ///
  /// In en, this message translates to:
  /// **'active days (best {best})'**
  String streakCaption(String best);

  /// No description provided for @medianSolve.
  ///
  /// In en, this message translates to:
  /// **'median solve'**
  String get medianSolve;

  /// No description provided for @freeBoard.
  ///
  /// In en, this message translates to:
  /// **'Free board'**
  String get freeBoard;

  /// No description provided for @boardSize.
  ///
  /// In en, this message translates to:
  /// **'Board size'**
  String get boardSize;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rules;

  /// No description provided for @rulesChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese (area)'**
  String get rulesChinese;

  /// No description provided for @rulesJapanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese (territory)'**
  String get rulesJapanese;

  /// No description provided for @komi.
  ///
  /// In en, this message translates to:
  /// **'Komi'**
  String get komi;

  /// No description provided for @startGame.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startGame;

  /// No description provided for @pass.
  ///
  /// In en, this message translates to:
  /// **'Pass'**
  String get pass;

  /// No description provided for @newGame.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get newGame;

  /// No description provided for @blackPassed.
  ///
  /// In en, this message translates to:
  /// **'Black passed'**
  String get blackPassed;

  /// No description provided for @whitePassed.
  ///
  /// In en, this message translates to:
  /// **'White passed'**
  String get whitePassed;

  /// No description provided for @koForbidden.
  ///
  /// In en, this message translates to:
  /// **'Ko, play elsewhere first'**
  String get koForbidden;

  /// No description provided for @suicideForbidden.
  ///
  /// In en, this message translates to:
  /// **'Suicide is not allowed'**
  String get suicideForbidden;

  /// No description provided for @markDeadHint.
  ///
  /// In en, this message translates to:
  /// **'Game over. Tap groups to mark them dead.'**
  String get markDeadHint;

  /// No description provided for @scoreLine.
  ///
  /// In en, this message translates to:
  /// **'Black {black} • White {white}'**
  String scoreLine(String black, String white);

  /// No description provided for @blackWinsBy.
  ///
  /// In en, this message translates to:
  /// **'Black wins by {margin}'**
  String blackWinsBy(String margin);

  /// No description provided for @whiteWinsBy.
  ///
  /// In en, this message translates to:
  /// **'White wins by {margin}'**
  String whiteWinsBy(String margin);

  /// No description provided for @draw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get draw;

  /// No description provided for @importPack.
  ///
  /// In en, this message translates to:
  /// **'Import language pack'**
  String get importPack;

  /// No description provided for @importPackHint.
  ///
  /// In en, this message translates to:
  /// **'A makago-lang file downloaded from the releases page'**
  String get importPackHint;

  /// No description provided for @getMoreLanguages.
  ///
  /// In en, this message translates to:
  /// **'Get more languages'**
  String get getMoreLanguages;

  /// No description provided for @getMoreLanguagesHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the MakaGO releases page in the browser'**
  String get getMoreLanguagesHint;

  /// No description provided for @packImported.
  ///
  /// In en, this message translates to:
  /// **'Language pack installed: {lang}'**
  String packImported(String lang);

  /// No description provided for @notAPack.
  ///
  /// In en, this message translates to:
  /// **'This file is not a MakaGO language pack'**
  String get notAPack;

  /// No description provided for @packRemoved.
  ///
  /// In en, this message translates to:
  /// **'Language pack removed'**
  String get packRemoved;

  /// No description provided for @languagePack.
  ///
  /// In en, this message translates to:
  /// **'Language pack'**
  String get languagePack;

  /// No description provided for @removeAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeAction;

  /// No description provided for @showOriginal.
  ///
  /// In en, this message translates to:
  /// **'Show original text'**
  String get showOriginal;

  /// No description provided for @showTranslation.
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get showTranslation;

  /// No description provided for @byLevel.
  ///
  /// In en, this message translates to:
  /// **'By level'**
  String get byLevel;

  /// No description provided for @nSolved.
  ///
  /// In en, this message translates to:
  /// **'{n} solved'**
  String nSolved(int n);

  /// No description provided for @komiDown.
  ///
  /// In en, this message translates to:
  /// **'Less komi'**
  String get komiDown;

  /// No description provided for @komiUp.
  ///
  /// In en, this message translates to:
  /// **'More komi'**
  String get komiUp;

  /// No description provided for @goalLifeAndDeath.
  ///
  /// In en, this message translates to:
  /// **'Life and death: live, or kill.'**
  String get goalLifeAndDeath;

  /// No description provided for @goalTesuji.
  ///
  /// In en, this message translates to:
  /// **'Tesuji: find the clever move.'**
  String get goalTesuji;

  /// No description provided for @goalJoseki.
  ///
  /// In en, this message translates to:
  /// **'Joseki: find the standard move.'**
  String get goalJoseki;

  /// No description provided for @goalFuseki.
  ///
  /// In en, this message translates to:
  /// **'Fuseki: find the best direction.'**
  String get goalFuseki;

  /// No description provided for @goalEndgame.
  ///
  /// In en, this message translates to:
  /// **'Endgame: find the biggest point.'**
  String get goalEndgame;

  /// No description provided for @goalBestMove.
  ///
  /// In en, this message translates to:
  /// **'Find the best move.'**
  String get goalBestMove;

  /// No description provided for @tapAgainToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Tap the same point again to confirm'**
  String get tapAgainToConfirm;

  /// No description provided for @dailyOneTry.
  ///
  /// In en, this message translates to:
  /// **'One try each, your rating counts'**
  String get dailyOneTry;

  /// No description provided for @leaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this one?'**
  String get leaveTitle;

  /// No description provided for @leaveDailyBody.
  ///
  /// In en, this message translates to:
  /// **'It counts as failed. One try a day, so you cannot come back to it.'**
  String get leaveDailyBody;

  /// No description provided for @leaveRankedBody.
  ///
  /// In en, this message translates to:
  /// **'It counts as failed and your rating moves.'**
  String get leaveRankedBody;

  /// No description provided for @leaveAction.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveAction;

  /// No description provided for @speedupTitle.
  ///
  /// In en, this message translates to:
  /// **'Play faster?'**
  String get speedupTitle;

  /// No description provided for @speedupBody.
  ///
  /// In en, this message translates to:
  /// **'Two settings cut the taps in half: the app can go to the next puzzle on its own, and one tap can play the stone with no confirmation. You can change them any time in the settings.'**
  String get speedupBody;

  /// No description provided for @speedupEnable.
  ///
  /// In en, this message translates to:
  /// **'Turn both on'**
  String get speedupEnable;

  /// No description provided for @speedupKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep as is'**
  String get speedupKeep;

  /// No description provided for @startHere.
  ///
  /// In en, this message translates to:
  /// **'Start here'**
  String get startHere;

  /// No description provided for @nothingSolvedYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing solved yet. The charts fill in as you solve.'**
  String get nothingSolvedYet;

  /// No description provided for @wrongWithDelta.
  ///
  /// In en, this message translates to:
  /// **'Wrong ({delta} rating)'**
  String wrongWithDelta(String delta);

  /// No description provided for @solvedWithDelta.
  ///
  /// In en, this message translates to:
  /// **'Solved! ({delta} rating)'**
  String solvedWithDelta(String delta);

  /// No description provided for @analyse.
  ///
  /// In en, this message translates to:
  /// **'Analyse'**
  String get analyse;

  /// No description provided for @aiDeadStones.
  ///
  /// In en, this message translates to:
  /// **'Mark dead stones (AI)'**
  String get aiDeadStones;

  /// No description provided for @analysisFailed.
  ///
  /// In en, this message translates to:
  /// **'The analysis engine stopped'**
  String get analysisFailed;

  /// No description provided for @analysisDepth.
  ///
  /// In en, this message translates to:
  /// **'Analysis depth'**
  String get analysisDepth;

  /// No description provided for @analysisDepthHint.
  ///
  /// In en, this message translates to:
  /// **'Deeper reads better and takes longer'**
  String get analysisDepthHint;

  /// No description provided for @depthFast.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get depthFast;

  /// No description provided for @depthNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get depthNormal;

  /// No description provided for @depthDeep.
  ///
  /// In en, this message translates to:
  /// **'Deep'**
  String get depthDeep;

  /// No description provided for @importNetwork.
  ///
  /// In en, this message translates to:
  /// **'Import the analysis network'**
  String get importNetwork;

  /// No description provided for @importNetworkHint.
  ///
  /// In en, this message translates to:
  /// **'A katago network file downloaded from the releases page'**
  String get importNetworkHint;

  /// No description provided for @getNetwork.
  ///
  /// In en, this message translates to:
  /// **'Get the analysis network'**
  String get getNetwork;

  /// No description provided for @getNetworkHint.
  ///
  /// In en, this message translates to:
  /// **'Opens the MakaGO releases page in the browser'**
  String get getNetworkHint;

  /// No description provided for @networkInstalled.
  ///
  /// In en, this message translates to:
  /// **'Analysis network installed: {label}'**
  String networkInstalled(String label);

  /// No description provided for @notANetwork.
  ///
  /// In en, this message translates to:
  /// **'This file is not a MakaGO analysis network'**
  String get notANetwork;

  /// No description provided for @networkRemoved.
  ///
  /// In en, this message translates to:
  /// **'Analysis network removed'**
  String get networkRemoved;

  /// No description provided for @analysisNetwork.
  ///
  /// In en, this message translates to:
  /// **'Analysis network'**
  String get analysisNetwork;

  /// No description provided for @networkMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'Analysis needs a network file'**
  String get networkMissingTitle;

  /// No description provided for @networkMissingBody.
  ///
  /// In en, this message translates to:
  /// **'The engine ships with the app, its neural network does not. Download it once from the releases page (3.7 MB), then import it here or open it with MakaGO. The app never downloads anything itself.'**
  String get networkMissingBody;

  /// No description provided for @downloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadAction;

  /// No description provided for @recommendedDepth.
  ///
  /// In en, this message translates to:
  /// **'Recommended depth'**
  String get recommendedDepth;

  /// No description provided for @recommendedDepthHint.
  ///
  /// In en, this message translates to:
  /// **'Times one analysis on this phone and picks the level'**
  String get recommendedDepthHint;

  /// No description provided for @depthRecommended.
  ///
  /// In en, this message translates to:
  /// **'Analysis depth set to {label} ({seconds}s)'**
  String depthRecommended(String label, String seconds);

  /// No description provided for @opponent.
  ///
  /// In en, this message translates to:
  /// **'Opponent'**
  String get opponent;

  /// No description provided for @opponentHuman.
  ///
  /// In en, this message translates to:
  /// **'Two players'**
  String get opponentHuman;

  /// No description provided for @yourColor.
  ///
  /// In en, this message translates to:
  /// **'Your colour'**
  String get yourColor;

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @colorRandom.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get colorRandom;

  /// No description provided for @makaStrength.
  ///
  /// In en, this message translates to:
  /// **'Maka\'s level'**
  String get makaStrength;

  /// No description provided for @makaAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto ({label})'**
  String makaAuto(String label);

  /// No description provided for @friendlyGame.
  ///
  /// In en, this message translates to:
  /// **'Friendly game'**
  String get friendlyGame;

  /// No description provided for @friendlyGameHint.
  ///
  /// In en, this message translates to:
  /// **'Maka learns nothing from this one'**
  String get friendlyGameHint;

  /// No description provided for @makaThinking.
  ///
  /// In en, this message translates to:
  /// **'Maka is thinking…'**
  String get makaThinking;

  /// No description provided for @makaNotCounting.
  ///
  /// In en, this message translates to:
  /// **'The game will no longer count for Maka\'s level. Continue?'**
  String get makaNotCounting;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @makaStartLine.
  ///
  /// In en, this message translates to:
  /// **'Let\'s play! I\'ll do my best.'**
  String get makaStartLine;

  /// No description provided for @makaCaptureLine.
  ///
  /// In en, this message translates to:
  /// **'Got some of your stones!'**
  String get makaCaptureLine;

  /// No description provided for @makaLostStonesLine.
  ///
  /// In en, this message translates to:
  /// **'Ouch, well spotted…'**
  String get makaLostStonesLine;

  /// No description provided for @makaWinLine.
  ///
  /// In en, this message translates to:
  /// **'I win this one! Rematch?'**
  String get makaWinLine;

  /// No description provided for @makaLossLine.
  ///
  /// In en, this message translates to:
  /// **'You got me. Well played!'**
  String get makaLossLine;

  /// No description provided for @skipAction.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipAction;

  /// No description provided for @freeIntroBoardTitle.
  ///
  /// In en, this message translates to:
  /// **'The free board'**
  String get freeIntroBoardTitle;

  /// No description provided for @freeIntroBoardBody.
  ///
  /// In en, this message translates to:
  /// **'A real goban to play on. Two players on one phone, or against Maka. Two passes end the game, then you mark the dead stones and the score is counted.'**
  String get freeIntroBoardBody;

  /// No description provided for @freeIntroMakaTitle.
  ///
  /// In en, this message translates to:
  /// **'Playing Maka'**
  String get freeIntroMakaTitle;

  /// No description provided for @freeIntroMakaBody.
  ///
  /// In en, this message translates to:
  /// **'Maka starts around your level and adjusts after every game: she steps down when she wins, up when she loses. You can also lock her on a fixed level to train against.'**
  String get freeIntroMakaBody;

  /// No description provided for @freeIntroFriendlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Friendly games'**
  String get freeIntroFriendlyTitle;

  /// No description provided for @freeIntroFriendlyBody.
  ///
  /// In en, this message translates to:
  /// **'A friendly game is just for fun: Maka learns nothing from it. In a normal game, using undo or the analysis also stops it from counting, the app asks you first.'**
  String get freeIntroFriendlyBody;

  /// No description provided for @freeIntroAnalysisTitle.
  ///
  /// In en, this message translates to:
  /// **'Analysis'**
  String get freeIntroAnalysisTitle;

  /// No description provided for @freeIntroAnalysisBody.
  ///
  /// In en, this message translates to:
  /// **'The Analyse button shows who leads and the best moves, on any game. It needs a small network file, downloaded once from the releases page.'**
  String get freeIntroAnalysisBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
