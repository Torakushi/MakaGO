import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../engine/katago_client.dart';
import '../engine/move_tree.dart';
import '../engine/puzzle_analysis.dart';
import '../engine/puzzle_engine.dart';
import '../domain/attempt_clock.dart';
import '../domain/language.dart';
import '../domain/lexicon.dart';
import '../domain/rating.dart' show rankLabel;
import '../goban/board.dart';
import '../domain/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/goal_labels.dart';
import '../goban/goban_view.dart';
import '../widgets/display_sheet.dart';
import '../widgets/mascot.dart';
import '../widgets/analysis_reading.dart';
import '../widgets/notes_panel.dart';

enum _Phase { playing, solved, failed }

class PuzzleScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final List<int> playlist;
  final int index;
  final AttemptMode mode;
  final KatagoClient? analysisClient;

  const PuzzleScreen({
    super.key,
    required this.repo,
    required this.user,
    required this.playlist,
    this.index = 0,
    this.mode = AttemptMode.browse,
    this.analysisClient,
  });

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  Puzzle? _puzzle;
  PuzzleEngine? _engine;
  static const _sandboxLimit = 12;

  _Phase _phase = _Phase.playing;
  Point<int>? _lastMove;
  Point<int>? _hintZone;
  final List<Board> _sandboxHistory = [];
  Stone _sandboxToPlay = Stone.black;
  bool _zoomed = true;
  bool _tapDirect = false;
  bool _confirmHintDone = true;
  bool _ghostPending = false;
  bool _solutionShown = false;
  bool _showMascot = true;
  bool _hideNotes = false;
  List<(Point<int>, Stone)> _solutionMoves = const [];
  int _solutionAt = 0;
  final List<List<String>> _noteStack = [];
  Map<String, String> _translations = const {};
  bool _hidden = false;
  late final PuzzleAnalysis _analyzer;
  bool _analysisOn = false;
  AnalysisResult? _analysisResult;
  int _analysisSeq = 0;
  String _depth = 'normal';
  List<LexiconEntry> _lexicon = const [];
  final AttemptClock _clock = AttemptClock();

  int get _puzzleId => widget.playlist[widget.index];

  List<String> get _notes => _noteStack.isEmpty ? const [] : _noteStack.last;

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
    _loadLexicon();
    _load();
  }

  // decoration only, it must never hold the board back
  Future<void> _loadLexicon() async {
    final l = await loadLexicon(await effectiveLanguage(widget.user));
    if (mounted) setState(() => _lexicon = l);
  }

  @override
  void dispose() {
    _analyzer.dispose();
    _clock.dispose();
    super.dispose();
  }

  Future<void> _load() async {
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
    final puzzle = await widget.repo.puzzle(_puzzleId);
    final lang = await effectivePuzzleLanguage(widget.user);
    final translations = await widget.repo.translationsFor(lang, {
      puzzle.name,
      if (puzzle.description != null) puzzle.description!,
      ...puzzle.root.allTexts(),
    });
    final hidden = (await widget.user.hiddenPuzzles()).contains(_puzzleId);
    if (!mounted) return;
    setState(() {
      _translations = translations;
      _hidden = hidden;
      _puzzle = puzzle;
      _engine = PuzzleEngine(
        root: puzzle.root,
        board: puzzle.board,
        playerColor: puzzle.toPlay,
        autoReply: !puzzle.manualOpponent,
      );
      _phase = _Phase.playing;
      _solutionShown = false;
      _solutionMoves = const [];
      _solutionAt = 0;
      _lastMove = null;
      _hintZone = null;
      _sandboxHistory.clear();
      _noteStack.clear();
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
    });
    _clock.restart();
  }

  // only the texts change, the position and the notes stack stay put
  Future<void> _reloadTexts() async {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    final lang = await effectivePuzzleLanguage(widget.user);
    final translations = await widget.repo.translationsFor(lang, {
      puzzle.name,
      if (puzzle.description != null) puzzle.description!,
      ...puzzle.root.allTexts(),
    });
    if (!mounted) return;
    setState(() => _translations = translations);
  }

  void _hint() {
    final moves = _engine!.solution();
    if (moves.isEmpty) return;
    setState(() => _hintZone = moves.first.$1);
  }

  void _onPlay(Point<int> p) {
    final engine = _engine!;
    // guided mode: only the shown moves are playable
    if (_puzzle!.fixedMoves && !engine.nextMoves.contains(p)) return;
    _confirmHintLearned();
    final result = engine.play(p);
    if (result.outcome == PlayOutcome.illegal) {
      _rejectIllegal();
      return;
    }
    setState(() {
      _hintZone = null;
      _lastMove = result.replies.isEmpty ? p : result.replies.last.$1;
      _noteStack.add(result.notes);
      switch (result.outcome) {
        case PlayOutcome.solved:
          _phase = _Phase.solved;
          _openSandbox(result);
          HapticFeedback.mediumImpact();
          widget.user.recordAttempt(
            _puzzleId,
            solved: true,
            mode: widget.mode,
            durationMs: _clock.stop(),
          );
          // a list of one has no "last one" to announce
          if (widget.playlist.length > 1 &&
              widget.index + 1 == widget.playlist.length) {
            _announceLast();
          }
        case PlayOutcome.wrong:
          _phase = _Phase.failed;
          _openSandbox(result);
          HapticFeedback.heavyImpact();
          widget.user.recordAttempt(
            _puzzleId,
            solved: false,
            mode: widget.mode,
            durationMs: _clock.stop(),
          );
        case PlayOutcome.advanced || PlayOutcome.illegal:
          break;
      }
    });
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

  // the puzzle is over, exploration is free
  void _openSandbox(PlayResult result) {
    _sandboxHistory.clear();
    final lastStone = result.replies.isEmpty
        ? _engine!.playerColor
        : result.replies.last.$2;
    _sandboxToPlay = lastStone == Stone.black ? Stone.white : Stone.black;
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
      _solutionShown = false;
      // back into the puzzle, no reading while it counts
      _analysisSeq++;
      _analysisOn = false;
      _analysisResult = null;
    });
    if (_analysisOn) _analyse();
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

  // rebuilt from the start position: after a wrong answer the cursor sits in
  // the wrong branch, and the sandbox may have left stones around
  void _showSolution() {
    final puzzle = _puzzle!;
    final engine = PuzzleEngine(
      root: puzzle.root,
      board: puzzle.board,
      playerColor: puzzle.toPlay,
      autoReply: !puzzle.manualOpponent,
    );
    final moves = engine.solution();
    if (moves.isEmpty) return;
    setState(() {
      _engine = engine;
      _hintZone = null;
      _lastMove = null;
      _noteStack.clear();
      _sandboxHistory.clear();
      _solutionShown = true;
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

  // the next button is gone on the last one, say the list is over instead
  // of leaving the player on a dead end
  Future<void> _announceLast() async {
    final progress = await widget.user.allProgress();
    // the attempt for this one may still be on its way to the database
    final solved = widget.playlist
        .where(
          (id) =>
              id == _puzzleId || progress[id]?.status == ProgressStatus.solved,
        )
        .length;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final leave = await showDialog<bool>(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.lastOneTitle),
        content: Text(l10n.solvedCount(solved, widget.playlist.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.stayHere),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.backToTheList),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    Navigator.pop(context);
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
    await widget.user.setPuzzleHidden(_puzzleId, !_hidden);
    if (!mounted) return;
    setState(() => _hidden = !_hidden);
  }

  void _goTo(int index) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PuzzleScreen(
          repo: widget.repo,
          user: widget.user,
          playlist: widget.playlist,
          index: index,
          mode: widget.mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final puzzle = _puzzle;
    final engine = _engine;
    if (puzzle == null || engine == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final goban = GobanView(
      board: engine.board,
      toPlay: _phase == _Phase.playing ? engine.toPlay : _sandboxToPlay,
      lastMove: _lastMove,
      hintZone: _hintZone,
      nextMoves: puzzle.fixedMoves && _phase == _Phase.playing
          ? engine.nextMoves
          : const [],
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

    final face = !_showMascot
        ? null
        : switch (_phase) {
            _Phase.solved => MascotFace.happy,
            _Phase.failed => MascotFace.sad,
            _Phase.playing =>
              widget.mode == AttemptMode.learn
                  ? MascotFace.teaching2
                  : MascotFace.neutral,
          };

    final hasNext = widget.index + 1 < widget.playlist.length;
    final panel = TutorPanel(
      face: face,
      status: _StatusBanner(
        phase: _phase,
        toPlay: engine.toPlay,
        solutionShown: _solutionShown,
      ),
      notes: NotesPanel(
        description: goalHint(l10n, puzzle) ?? puzzle.description,
        notes: _notes,
        translations: _translations,
        lexicon: _lexicon,
        // the tutorials teach through their texts, they never fold
        startCollapsed: _hideNotes && widget.mode != AttemptMode.learn,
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
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            IconButton(
              tooltip: _zoomed ? l10n.fullBoard : l10n.zoomRegion,
              icon: Icon(_zoomed ? Icons.zoom_out_map : Icons.zoom_in_map),
              onPressed: () => setState(() => _zoomed = !_zoomed),
            ),
            if (_phase == _Phase.playing)
              IconButton(
                tooltip: l10n.hint,
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: _hintZone != null ? null : _hint,
              ),
            IconButton(
              tooltip: l10n.retry,
              icon: const Icon(Icons.replay),
              onPressed: _load,
            ),
            IconButton(
              tooltip: l10n.undoOneStone,
              icon: const Icon(Icons.undo),
              onPressed: _canUndo ? _undo : null,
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
            if (_phase != _Phase.playing && _analyzer.available)
              IconButton(
                tooltip: l10n.analyse,
                icon: const Icon(Icons.insights),
                isSelected: _analysisOn,
                onPressed: _toggleAnalysis,
              ),
            if (_phase != _Phase.playing &&
                puzzle.collectionId < tutorialCollectionsStart)
              IconButton(
                tooltip: _hidden ? l10n.unhidePuzzle : l10n.hidePuzzle,
                icon: const Icon(Icons.block),
                isSelected: _hidden,
                onPressed: _toggleHidden,
              ),
            if (hasNext && _phase != _Phase.playing)
              IconButton(
                tooltip: l10n.nextPuzzle,
                icon: const Icon(Icons.arrow_forward),
                onPressed: () => _goTo(widget.index + 1),
              ),
          ],
        ),
        if (_analysisOn) AnalysisReading(result: _analysisResult),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Builder(
          builder: (context) {
            final name = _translations[puzzle.name] ?? puzzle.name;
            final tutorial = puzzle.collectionId >= tutorialCollectionsStart;
            return Text(
              puzzle.rank == null || tutorial
                  ? name
                  : '$name • ${rankLabel(puzzle.rank!)}',
            );
          },
        ),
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
      body: SafeArea(
        child: OrientationBuilder(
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
                  // the board is as wide as the screen and its height follows
                  // the zoomed region: a tall screen leaves height over.
                  // the card takes it instead of leaving a hole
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
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: goban,
                  ),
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
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final _Phase phase;
  final Stone toPlay;

  final bool solutionShown;

  const _StatusBanner({
    required this.phase,
    required this.toPlay,
    this.solutionShown = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    if (solutionShown) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          l10n.hereIsTheSolution,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      );
    }
    final (text, color) = switch (phase) {
      _Phase.playing => (
        toPlay == Stone.black ? l10n.blackToPlay : l10n.whiteToPlay,
        Theme.of(context).colorScheme.onSurface,
      ),
      _Phase.solved => (l10n.solvedExplore, solvedColor(brightness)),
      _Phase.failed => (l10n.wrongExplore, failedColor(brightness)),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
