import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/attempt_clock.dart';
import '../domain/calibration.dart';
import '../domain/daily.dart';
import '../domain/language.dart';
import '../domain/lexicon.dart';
import '../domain/quick_play.dart';
import '../domain/rating.dart';
import '../engine/katago_client.dart';
import '../engine/move_tree.dart';
import '../engine/puzzle_analysis.dart';
import '../engine/puzzle_engine.dart';
import '../goban/board.dart';
import '../domain/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/goal_labels.dart';
import '../goban/goban_view.dart';
import '../widgets/analysis_reading.dart';
import '../widgets/display_sheet.dart';
import '../widgets/mascot.dart';
import '../widgets/notes_panel.dart';
import 'puzzle_screen.dart';

const sessionLength = 10;

enum _Phase { pick, loading, playing, solved, failed, recap, empty }

class QuickPlayScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  // when set, the screen plays these three instead of picking: daily mode
  final List<int>? dailyIds;
  final int dailyStartSlot;
  final KatagoClient? analysisClient;

  const QuickPlayScreen({
    super.key,
    required this.repo,
    required this.user,
    this.dailyIds,
    this.dailyStartSlot = 0,
    this.analysisClient,
  });

  @override
  State<QuickPlayScreen> createState() => _QuickPlayScreenState();
}

class _QuickPlayScreenState extends State<QuickPlayScreen> {
  QuickPlayPicker? _picker;
  Calibration? _calibration;
  DailyStore? _dailyStore;
  DailyState? _dailyState;
  int _dailySlot = 0;

  bool get _isDaily => widget.dailyIds != null;
  final AttemptClock _clock = AttemptClock();
  AttemptMode _mode = AttemptMode.ranked;

  _Phase _phase = _Phase.pick;
  Puzzle? _puzzle;
  PuzzleEngine? _engine;
  double? _effectiveRank;
  Point<int>? _lastMove;
  Point<int>? _hintZone;
  bool _hintUsed = false;
  bool _firstAttempt = true;
  bool _zoomed = true;
  bool _autoNext = false;
  bool _tapDirect = false;
  bool _confirmHintDone = true;
  bool _ghostPending = false;
  bool _showMascot = true;
  bool _hideNotes = false;
  bool _surprise = false;
  List<(Point<int>, Stone)> _solutionMoves = const [];
  int _solutionAt = 0;
  static const _sandboxLimit = 12;
  final List<Board> _sandboxHistory = [];
  Stone _sandboxToPlay = Stone.black;

  List<String> get _notes => _noteStack.isEmpty ? const [] : _noteStack.last;

  double _rating = 0;
  double _sessionStartRating = 0;
  double? _lastDelta;
  int _played = 0;
  int _solvedCount = 0;
  final Set<int> _sessionIds = {};
  final Set<int> _countedIds = {};
  // first result of each puzzle, in play order, for the recap list
  final List<({int id, String name, bool solved, int? rank})> _results = [];
  String? _collectionName;
  final List<List<String>> _noteStack = [];
  Map<String, String> _translations = const {};
  bool _hidden = false;
  late final PuzzleAnalysis _analyzer;
  bool _analysisOn = false;
  AnalysisResult? _analysisResult;
  int _analysisSeq = 0;
  String _depth = 'normal';
  List<LexiconEntry> _lexicon = const [];

  @override
  void initState() {
    super.initState();
    _analyzer = PuzzleAnalysis(testClient: widget.analysisClient);
    _analyzer.init().then((_) {
      if (mounted) setState(() {});
    });
    widget.user.stringSetting(UserRepository.settingAnalysisDepth).then((v) {
      if (mounted && v != null) setState(() => _depth = v);
    });
    if (_isDaily) {
      _mode = AttemptMode.ranked;
      _startDaily();
    }
  }

  @override
  void dispose() {
    _analyzer.dispose();
    _clock.dispose();
    super.dispose();
  }

  // decoration only, it must never hold the board back
  Future<void> _loadLexicon() async {
    final l = await loadLexicon(await effectiveLanguage(widget.user));
    if (mounted) setState(() => _lexicon = l);
  }

  Future<void> _startSession() async {
    _loadLexicon();
    _calibration = await Calibration.load(widget.user);
    _picker = QuickPlayPicker(
      puzzles: widget.repo,
      user: widget.user,
      calibration: _calibration,
    );
    _autoNext = await widget.user.boolSetting(
      UserRepository.settingAutoNext,
      fallback: false,
    );
    _tapDirect = await widget.user.boolSetting(
      UserRepository.settingTapDirect,
      fallback: false,
    );
    _confirmHintDone =
        _tapDirect ||
        await widget.user.boolSetting(
          UserRepository.kvTapConfirmSeen,
          fallback: false,
        );
    _showMascot = await widget.user.boolSetting(
      UserRepository.settingShowMascot,
      fallback: true,
    );
    _hideNotes = await widget.user.boolSetting(
      UserRepository.settingHideNotes,
      fallback: false,
    );
    _rating = (await widget.user.rating()) ?? 15;
    _sessionStartRating = _rating;
    _played = 0;
    _solvedCount = 0;
    _sessionIds.clear();
    _countedIds.clear();
    _results.clear();
    // today's dailies stay out of the normal pool
    final store = DailyStore(puzzles: widget.repo, user: widget.user);
    final daily = await store.load(DateTime.now());
    if (daily != null) _sessionIds.addAll(daily.ids);
    await _loadNext();
  }

  Future<void> _startDaily() async {
    _loadLexicon();
    _calibration = await Calibration.load(widget.user);
    _dailyStore = DailyStore(puzzles: widget.repo, user: widget.user);
    _autoNext = false;
    _tapDirect = await widget.user.boolSetting(
      UserRepository.settingTapDirect,
      fallback: false,
    );
    _confirmHintDone =
        _tapDirect ||
        await widget.user.boolSetting(
          UserRepository.kvTapConfirmSeen,
          fallback: false,
        );
    _showMascot = await widget.user.boolSetting(
      UserRepository.settingShowMascot,
      fallback: true,
    );
    _hideNotes = await widget.user.boolSetting(
      UserRepository.settingHideNotes,
      fallback: false,
    );
    _rating = (await widget.user.rating()) ?? 15;
    _sessionStartRating = _rating;
    _dailyState = await _dailyStore!.load(DateTime.now(), rating: _rating);
    if (_dailyState == null) {
      if (mounted) setState(() => _phase = _Phase.empty);
      return;
    }
    await _loadDailySlot(widget.dailyStartSlot);
  }

  Future<void> _loadDailySlot(int slot) async {
    _dailySlot = slot;
    await _loadPuzzle(_dailyState!.ids[slot]);
  }

  int? _nextPendingDailySlot() {
    final states = _dailyState!.states;
    for (var i = 0; i < states.length; i++) {
      if (i != _dailySlot && states[i] == DailySlotState.pending) return i;
    }
    return null;
  }

  Future<void> _loadNext() async {
    setState(() => _phase = _Phase.loading);
    final summary = await _picker!.next(_rating, excluded: _sessionIds);
    if (!mounted) return;
    if (summary == null) {
      setState(() => _phase = _Phase.empty);
      return;
    }
    await _loadPuzzle(summary.id);
  }

  Future<void> _loadPuzzle(int id) async {
    setState(() => _phase = _Phase.loading);
    final puzzle = await widget.repo.puzzle(id);
    final countsForRating = await widget.user.countsForRating(id);
    final collectionName = await widget.repo.collectionName(
      puzzle.collectionId,
    );
    final lang = await effectivePuzzleLanguage(widget.user);
    final translations = await widget.repo.translationsFor(lang, {
      puzzle.name,
      ?collectionName,
      if (puzzle.description != null) puzzle.description!,
      ...puzzle.root.allTexts(),
    });
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
      _collectionName = collectionName;
      _translations = translations;
      _engine = PuzzleEngine(
        root: puzzle.root,
        board: puzzle.board,
        playerColor: puzzle.toPlay,
      );
      _sessionIds.add(puzzle.id);
      _effectiveRank = puzzle.rank == null
          ? null
          : _calibration!.effectiveRank(
              puzzleId: puzzle.id,
              collectionId: puzzle.collectionId,
              rank: puzzle.rank!,
            );
      _firstAttempt = _mode == AttemptMode.ranked && countsForRating;
      _hidden = false;
      _hintUsed = false;
      _hintZone = null;
      _lastMove = null;
      _lastDelta = null;
      _noteStack.clear();
      _sandboxHistory.clear();
      _solutionMoves = const [];
      _solutionAt = 0;
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
      _phase = _Phase.playing;
    });
    _clock.restart();
  }

  Future<void> _finish({required bool solved, Stone? sandboxStart}) async {
    final durationMs = _clock.stop();
    _surprise =
        solved &&
        _effectiveRank != null &&
        expectedScore(_rating, _effectiveRank!) < 0.3;
    if (_countedIds.add(_puzzle!.id)) {
      _played += 1;
      if (solved) _solvedCount += 1;
      _results.add((
        id: _puzzle!.id,
        name: _translations[_puzzle!.name] ?? _puzzle!.name,
        solved: solved,
        rank: _effectiveRank?.round(),
      ));
    }
    if (_firstAttempt && _puzzle!.rank != null) {
      _firstAttempt = false;
      final playerBefore = _rating;
      final updated = updatedRating(
        _rating,
        _effectiveRank!,
        solved: solved,
        hintUsed: _hintUsed,
      );
      _lastDelta = updated - _rating;
      _rating = updated;
      await widget.user.setRating(updated);
      await _calibration!.recordRankedResult(
        puzzleId: _puzzle!.id,
        collectionId: _puzzle!.collectionId,
        rank: _puzzle!.rank!,
        playerRating: playerBefore,
        solved: solved,
        durationMs: durationMs,
      );
    } else {
      _lastDelta = null;
    }
    await widget.user.recordAttempt(
      _puzzle!.id,
      solved: solved,
      mode: _mode,
      durationMs: durationMs,
      hintUsed: _hintUsed,
      ratingAfter: _lastDelta == null ? null : _rating,
    );
    if (_isDaily && _dailyState!.states[_dailySlot] == DailySlotState.pending) {
      _dailyState = await _dailyStore!.record(
        _dailyState!,
        _dailySlot,
        solved ? DailySlotState.solved : DailySlotState.failed,
        DateTime.now(),
      );
    }
    if (!mounted) return;
    final shown = solved ? _Phase.solved : _Phase.failed;
    setState(() {
      _phase = shown;
      _sandboxHistory.clear();
      _sandboxToPlay = sandboxStart ?? _engine!.playerColor;
    });
    if (_autoNext) {
      final id = _puzzle!.id;
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted &&
          _phase == shown &&
          _puzzle!.id == id &&
          _sandboxHistory.isEmpty) {
        _next();
      }
    }
  }

  void _sandboxPlay(Point<int> p) {
    if (_sandboxHistory.length >= _sandboxLimit) return;
    final engine = _engine!;
    if (engine.board.isSuicide(p, _sandboxToPlay)) {
      _rejectIllegal();
      return;
    }
    setState(() {
      _sandboxHistory.add(engine.board);
      _noteStack.add(const []);
      engine.board = engine.board.place(p, _sandboxToPlay);
      _lastMove = p;
      _sandboxToPlay = _sandboxToPlay == Stone.black
          ? Stone.white
          : Stone.black;
    });
    if (_analysisOn) _analyse();
  }

  void _rejectIllegal() {
    HapticFeedback.heavyImpact();
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.suicideForbidden),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  bool get _canUndo => _sandboxHistory.isNotEmpty || _engine!.canUndo;

  // pops the exploring stones first, then walks back into the puzzle
  void _undo() {
    final engine = _engine!;
    setState(() {
      if (_noteStack.isNotEmpty) _noteStack.removeLast();
      if (_sandboxHistory.isNotEmpty) {
        engine.board = _sandboxHistory.removeLast();
        _sandboxToPlay = _sandboxToPlay == Stone.black
            ? Stone.white
            : Stone.black;
        _lastMove = null;
        return;
      }
      _lastMove = engine.undo();
      _hintZone = null;
      _phase = _Phase.playing;
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
    });
    if (_analysisOn) _analyse();
  }

  void _onPlay(Point<int> p) {
    _confirmHintLearned();
    final result = _engine!.play(p);
    if (result.outcome == PlayOutcome.illegal) {
      _rejectIllegal();
      return;
    }
    setState(() {
      _hintZone = null;
      _lastMove = result.replies.isEmpty ? p : result.replies.last.$1;
      _noteStack.add(result.notes);
    });
    if (result.outcome == PlayOutcome.advanced) return;
    final lastStone = result.replies.isEmpty
        ? _engine!.playerColor
        : result.replies.last.$2;
    _finish(
      solved: result.outcome == PlayOutcome.solved,
      sandboxStart: lastStone == Stone.black ? Stone.white : Stone.black,
    );
  }

  Future<void> _reloadTexts() async {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    final lang = await effectivePuzzleLanguage(widget.user);
    final collectionName = _collectionName;
    final translations = await widget.repo.translationsFor(lang, {
      puzzle.name,
      ?collectionName,
      if (puzzle.description != null) puzzle.description!,
      ...puzzle.root.allTexts(),
    });
    if (!mounted) return;
    setState(() => _translations = translations);
  }

  void _hint() {
    final moves = _engine!.solution();
    if (moves.isEmpty) return;
    setState(() {
      _hintUsed = true;
      _hintZone = moves.first.$1;
    });
  }

  // rebuilt from the start position: after a wrong answer the cursor sits in
  // the wrong branch, and the sandbox may have left stones around
  void _showSolution() {
    final puzzle = _puzzle!;
    final engine = PuzzleEngine(
      root: puzzle.root,
      board: puzzle.board,
      playerColor: puzzle.toPlay,
    );
    final moves = engine.solution();
    if (moves.isEmpty) return;
    setState(() {
      _engine = engine;
      _hintZone = null;
      _lastMove = null;
      _noteStack.clear();
      _sandboxHistory.clear();
      // the sandbox continues the replayed line, not the failed one
      _sandboxToPlay = moves.last.$2 == Stone.black ? Stone.white : Stone.black;
      _solutionMoves = moves;
      _solutionAt = 0;
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
    });
    // the first move lands right away, the rest waits for the step button
    _solutionStep();
  }

  bool get _stepping => _solutionAt < _solutionMoves.length;

  void _solutionStep() {
    final (point, color) = _solutionMoves[_solutionAt];
    setState(() {
      _engine!.board = _engine!.board.place(point, color);
      _lastMove = point;
      _solutionAt++;
    });
  }

  // shown under the board until the player confirms a stone once, then never
  void _ghostWaiting() {
    if (_confirmHintDone) return;
    setState(() => _ghostPending = true);
  }

  Future<void> _confirmHintLearned() async {
    if (_confirmHintDone) return;
    setState(() {
      _confirmHintDone = true;
      _ghostPending = false;
    });
    await widget.user.setBoolSetting(UserRepository.kvTapConfirmSeen, true);
  }

  Future<void> _retry() async {
    final puzzle = await widget.repo.puzzle(_puzzle!.id);
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
      _engine = PuzzleEngine(
        root: puzzle.root,
        board: puzzle.board,
        playerColor: puzzle.toPlay,
      );
      _firstAttempt = false;
      _hintZone = null;
      _lastMove = null;
      _noteStack.clear();
      _sandboxHistory.clear();
      _solutionMoves = const [];
      _solutionAt = 0;
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
      _phase = _Phase.playing;
    });
    _clock.restart();
  }

  void _toggleAnalysis() {
    if (_analysisOn) {
      setState(() {
        _analysisSeq++;
        _analysisOn = false;
        _analysisResult = null;
      });
      return;
    }
    if (_analyzer.gone()) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.analysisFailed)));
      return;
    }
    setState(() => _analysisOn = true);
    _analyse();
  }

  Future<void> _analyse() async {
    final engine = _engine;
    if (engine == null) return;
    final seq = ++_analysisSeq;
    setState(() => _analysisResult = null);
    final result = await _analyzer.analyse(
      board: engine.board,
      toPlay: _sandboxToPlay,
      maxVisits: depthVisits(_depth),
    );
    if (!mounted || seq != _analysisSeq || !_analysisOn) return;
    if (result == null) {
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _analysisOn = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.analysisFailed)));
      return;
    }
    setState(() => _analysisResult = result);
  }

  Future<void> _toggleHidden() async {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    await widget.user.setPuzzleHidden(puzzle.id, !_hidden);
    if (!mounted) return;
    setState(() => _hidden = !_hidden);
  }

  void _next() {
    if (_isDaily) {
      final slot = _nextPendingDailySlot();
      if (slot == null) {
        setState(() => _phase = _Phase.recap);
      } else {
        _loadDailySlot(slot);
      }
      return;
    }
    if (_played >= sessionLength) {
      setState(() => _phase = _Phase.recap);
      _offerSpeedup();
    } else {
      _loadNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final title = switch (_phase) {
      _ when _isDaily => '${l10n.dailyTitle} • ${ratingLabel(_rating)}',
      _Phase.pick => l10n.quickPlay,
      _ when _mode == AttemptMode.training => l10n.training,
      _ => '${l10n.quickPlay} • ${ratingLabel(_rating)}',
    };
    // leaving mid solve burns the attempt: a daily has one try a day, and a
    // ranked puzzle would otherwise be free to look at and walk away from
    final atStake =
        _phase == _Phase.playing &&
        (_isDaily
            ? _dailyState != null &&
                  _dailyState!.states[_dailySlot] == DailySlotState.pending
            : _firstAttempt && _puzzle?.rank != null);
    return PopScope(
      canPop: !atStake,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (!await _confirmLeave()) return;
        await _finish(solved: false);
        if (!mounted) return;
        // ignore: use_build_context_synchronously
        Navigator.pop(context);
      },
      child: _scaffold(context, title),
    );
  }

  // measured on the pixel: a session costs three taps a puzzle with both of
  // these off, one with both on. offered once, at the end of a session
  Future<void> _offerSpeedup() async {
    if (_autoNext && _tapDirect) return;
    if (await widget.user.boolSetting(
      UserRepository.kvSpeedupOffered,
      fallback: false,
    )) {
      return;
    }
    await widget.user.setBoolSetting(UserRepository.kvSpeedupOffered, true);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final yes = await showDialog<bool>(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.speedupTitle),
        content: Text(l10n.speedupBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.speedupKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.speedupEnable),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await widget.user.setBoolSetting(UserRepository.settingAutoNext, true);
    await widget.user.setBoolSetting(UserRepository.settingTapDirect, true);
    if (!mounted) return;
    setState(() {
      _autoNext = true;
      _tapDirect = true;
      _confirmHintDone = true;
    });
  }

  // the attempt dies with the screen, say it before it happens
  Future<bool> _confirmLeave() async {
    final l10n = AppLocalizations.of(context)!;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.leaveTitle),
        content: Text(_isDaily ? l10n.leaveDailyBody : l10n.leaveRankedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.leaveAction),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  Widget _scaffold(BuildContext context, String title) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: l10n.display,
            icon: const Icon(Icons.tune),
            onPressed: () => showDisplaySheet(
              context,
              user: widget.user,
              repo: widget.repo,
              onPuzzleLanguageChanged: _reloadTexts,
            ),
          ),
        ],
      ),
      body: SafeArea(child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    switch (_phase) {
      case _Phase.pick:
        return _modePicker(context);
      case _Phase.loading:
        return const Center(child: CircularProgressIndicator());
      case _Phase.empty:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              AppLocalizations.of(context)!.noPuzzleAvailable,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        );
      case _Phase.recap:
        return _recap(context);
      case _Phase.playing:
      case _Phase.solved:
      case _Phase.failed:
        return _puzzleBody(context);
    }
  }

  Widget _modePicker(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(l10n.howToPlay, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () {
              _mode = AttemptMode.ranked;
              _startSession();
            },
            icon: const Icon(Icons.trending_up),
            label: Text(l10n.ranked),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              _mode = AttemptMode.training;
              _startSession();
            },
            icon: const Icon(Icons.fitness_center),
            label: Text(l10n.trainingNoRating),
          ),
        ],
      ),
    );
  }

  Widget _puzzleBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final puzzle = _puzzle!;
    final engine = _engine!;
    final face = !_showMascot
        ? null
        : switch (_phase) {
            _Phase.solved =>
              _surprise ? MascotFace.surprised : MascotFace.happy,
            _Phase.failed => MascotFace.sad,
            _ => MascotFace.neutral,
          };
    final goban = GobanView(
      board: engine.board,
      toPlay: _phase == _Phase.playing ? puzzle.toPlay : _sandboxToPlay,
      lastMove: _lastMove,
      hintZone: _hintZone,
      marks: _analysisOn && _analysisResult != null
          ? [
              for (final (i, m) in _analysisResult!.bestMoves.indexed)
                BoardMark(m.point, const ['A', 'B', 'C'][i]),
            ]
          : engine.marks,
      zoomed: _zoomed,
      tapDirect: _tapDirect,
      // no free stones in the middle of a replayed line
      onPlay: _phase == _Phase.playing
          ? _onPlay
          : _stepping
          ? (_) {}
          : _sandboxPlay,
      onGhost: _ghostWaiting,
    );

    final panel = TutorPanel(
      face: face,
      status: _StatusLine(phase: _phase, delta: _lastDelta),
      notes: NotesPanel(
        description: goalHint(l10n, puzzle) ?? puzzle.description,
        notes: _notes,
        translations: _translations,
        lexicon: _lexicon,
        startCollapsed: _hideNotes,
      ),
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_ghostPending)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              l10n.tapAgainToConfirm,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        Text(
          _isDaily
              ? '${_dailySlot + 1}/${_dailyState?.ids.length ?? 3}'
                    '${_effectiveRank == null ? '' : ' • ${rankLabel(_effectiveRank!.round())}'}'
              : '${_played < sessionLength ? _played + 1 : sessionLength}/$sessionLength'
                    '${_effectiveRank == null ? '' : ' • ${rankLabel(_effectiveRank!.round())}'}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            IconButton(
              tooltip: _zoomed ? l10n.fullBoard : l10n.zoomRegion,
              icon: Icon(_zoomed ? Icons.zoom_out_map : Icons.zoom_in_map),
              onPressed: () => setState(() => _zoomed = !_zoomed),
            ),
            IconButton(
              tooltip: l10n.undoOneStone,
              icon: const Icon(Icons.undo),
              onPressed: _canUndo ? _undo : null,
            ),
            if (_phase == _Phase.playing) ...[
              IconButton(
                tooltip: l10n.hintHalves,
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: _hintUsed ? null : _hint,
              ),
              IconButton(
                tooltip: l10n.giveUp,
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => _finish(solved: false),
              ),
            ] else ...[
              IconButton(
                tooltip: l10n.retryNoRating,
                icon: const Icon(Icons.replay),
                onPressed: _retry,
              ),
              if (_phase == _Phase.failed)
                IconButton(
                  tooltip: l10n.showSolution,
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: _showSolution,
                ),
              if (_stepping)
                IconButton(
                  tooltip: l10n.nextMove,
                  icon: const Icon(Icons.redo),
                  onPressed: _solutionStep,
                ),
              if (_analyzer.available)
                IconButton(
                  tooltip: l10n.analyse,
                  icon: const Icon(Icons.insights),
                  isSelected: _analysisOn,
                  onPressed: _toggleAnalysis,
                ),
              IconButton(
                tooltip: _hidden ? l10n.unhidePuzzle : l10n.hidePuzzle,
                icon: const Icon(Icons.block),
                isSelected: _hidden,
                onPressed: _toggleHidden,
              ),
              IconButton(
                tooltip: l10n.next,
                icon: const Icon(Icons.arrow_forward),
                onPressed: _next,
              ),
            ],
          ],
        ),
        if (_analysisOn) AnalysisReading(result: _analysisResult),
        // once it is over the name can no longer spoil anything, and it
        // is what lets the player find the puzzle again
        if (_phase == _Phase.solved || _phase == _Phase.failed)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              [
                _translations[puzzle.name] ?? puzzle.name,
                if (_collectionName != null)
                  _translations[_collectionName!] ?? _collectionName!,
              ].join('  ·  '),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );

    return OrientationBuilder(
      builder: (context, orientation) {
        if (orientation == Orientation.portrait) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                  ),
                  child: goban,
                ),
              ),
              // same as the puzzle screen: the card takes the height the
              // board cannot use, instead of leaving a hole above the buttons
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: panel,
                    ),
                  ),
                ),
              ),
              controls,
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: Padding(padding: const EdgeInsets.all(12), child: goban),
            ),
            SizedBox(
              width: 260,
              child: Column(
                children: [
                  Expanded(child: SingleChildScrollView(child: panel)),
                  controls,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _recap(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final delta = _rating - _sessionStartRating;
    return Column(
      children: [
        const SizedBox(height: 24),
        Text(
          l10n.sessionDone,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(l10n.solvedCount(_solvedCount, _played)),
        if (_mode == AttemptMode.ranked)
          Text(
            l10n.ratingChange(
              ratingLabel(_sessionStartRating),
              ratingLabel(_rating),
              '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)}',
            ),
          ),
        const SizedBox(height: 12),
        // the played puzzles, tap one to look at it again outside the rating
        Expanded(
          child: ListView(
            children: [
              for (final r in _results)
                ListTile(
                  dense: true,
                  leading: Icon(
                    r.solved ? Icons.check_circle : Icons.cancel,
                    color: r.solved
                        ? solvedColor(brightness)
                        : failedColor(brightness),
                  ),
                  title: Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: r.rank == null ? null : Text(rankLabel(r.rank!)),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PuzzleScreen(
                        repo: widget.repo,
                        user: widget.user,
                        playlist: [r.id],
                        mode: AttemptMode.browse,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_isDaily)
          FilledButton(onPressed: _startSession, child: Text(l10n.playAgain)),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.home),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  final _Phase phase;
  final double? delta;

  const _StatusLine({required this.phase, required this.delta});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final (text, color) = switch (phase) {
      _Phase.solved => (
        delta == null
            ? l10n.solvedBang
            : l10n.solvedWithDelta('+${delta!.toStringAsFixed(1)}'),
        solvedColor(brightness),
      ),
      _Phase.failed => (
        delta == null
            ? l10n.wrong
            : l10n.wrongWithDelta(delta!.toStringAsFixed(1)),
        failedColor(brightness),
      ),
      _ => (l10n.yourMove, Theme.of(context).colorScheme.onSurface),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
