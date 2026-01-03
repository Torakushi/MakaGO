import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/attempt_clock.dart';
import '../domain/calibration.dart';
import '../domain/quick_play.dart';
import '../domain/rating.dart';
import '../engine/puzzle_engine.dart';
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../widgets/mascot.dart';
import '../widgets/notes_panel.dart';

const sessionLength = 10;

enum _Phase { pick, loading, playing, solved, failed, recap, empty }

class QuickPlayScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const QuickPlayScreen({super.key, required this.repo, required this.user});

  @override
  State<QuickPlayScreen> createState() => _QuickPlayScreenState();
}

class _QuickPlayScreenState extends State<QuickPlayScreen> {
  QuickPlayPicker? _picker;
  Calibration? _calibration;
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
  bool _showMascot = true;
  bool _surprise = false;
  static const _sandboxLimit = 12;
  final List<Board> _sandboxHistory = [];
  Stone _sandboxToPlay = Stone.black;

  double _rating = 0;
  double _sessionStartRating = 0;
  double? _lastDelta;
  int _played = 0;
  int _solvedCount = 0;
  final Set<int> _sessionIds = {};
  final Set<int> _countedIds = {};
  List<String> _notes = [];

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Future<void> _startSession() async {
    _calibration = await Calibration.load(widget.user);
    _picker = QuickPlayPicker(
        puzzles: widget.repo, user: widget.user, calibration: _calibration);
    _autoNext = await widget.user
        .boolSetting(UserRepository.settingAutoNext, fallback: false);
    _tapDirect = await widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false);
    _showMascot = await widget.user
        .boolSetting(UserRepository.settingShowMascot, fallback: true);
    _rating = (await widget.user.rating()) ?? 15;
    _sessionStartRating = _rating;
    _played = 0;
    _solvedCount = 0;
    _sessionIds.clear();
    _countedIds.clear();
    await _loadNext();
  }

  Future<void> _loadNext() async {
    setState(() => _phase = _Phase.loading);
    final summary = await _picker!.next(_rating, excluded: _sessionIds);
    if (!mounted) return;
    if (summary == null) {
      setState(() => _phase = _Phase.empty);
      return;
    }
    final puzzle = await widget.repo.puzzle(summary.id);
    final countsForRating = await widget.user.countsForRating(summary.id);
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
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
              rank: puzzle.rank!);
      _firstAttempt = _mode == AttemptMode.ranked && countsForRating;
      _hintUsed = false;
      _hintZone = null;
      _lastMove = null;
      _lastDelta = null;
      _notes = [];
      _sandboxHistory.clear();
      _phase = _Phase.playing;
    });
    _clock.restart();
  }

  Future<void> _finish({required bool solved, Stone? sandboxStart}) async {
    final durationMs = _clock.stop();
    _surprise = solved &&
        _effectiveRank != null &&
        expectedScore(_rating, _effectiveRank!) < 0.3;
    if (_countedIds.add(_puzzle!.id)) {
      _played += 1;
      if (solved) _solvedCount += 1;
    }
    if (_firstAttempt && _puzzle!.rank != null) {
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
    if (!mounted) return;
    final shown = solved ? _Phase.solved : _Phase.failed;
    setState(() {
      _phase = shown;
      if (!solved) {
        _sandboxHistory.clear();
        _sandboxToPlay = sandboxStart ?? _engine!.playerColor;
      }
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
    setState(() {
      _sandboxHistory.add(engine.board);
      engine.board = engine.board.place(p, _sandboxToPlay);
      _lastMove = p;
      _sandboxToPlay =
          _sandboxToPlay == Stone.black ? Stone.white : Stone.black;
    });
  }

  void _sandboxUndo() {
    if (_sandboxHistory.isEmpty) return;
    setState(() {
      _engine!.board = _sandboxHistory.removeLast();
      _sandboxToPlay =
          _sandboxToPlay == Stone.black ? Stone.white : Stone.black;
      _lastMove = null;
    });
  }

  void _onPlay(Point<int> p) {
    final result = _engine!.play(p);
    setState(() {
      _hintZone = null;
      _lastMove = result.replies.isEmpty ? p : result.replies.last.$1;
      _notes = [..._notes, ...result.notes];
    });
    switch (result.outcome) {
      case PlayOutcome.solved:
        _finish(solved: true);
      case PlayOutcome.wrong:
        final lastStone = result.replies.isEmpty
            ? _engine!.playerColor
            : result.replies.last.$2;
        _finish(
          solved: false,
          sandboxStart:
              lastStone == Stone.black ? Stone.white : Stone.black,
        );
      case PlayOutcome.advanced:
        break;
    }
  }

  void _hint() {
    final moves = _engine!.solution();
    if (moves.isEmpty) return;
    setState(() {
      _hintUsed = true;
      _hintZone = moves.first.$1;
    });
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
      _notes = [];
      _sandboxHistory.clear();
      _phase = _Phase.playing;
    });
    _clock.restart();
  }

  void _next() {
    if (_played >= sessionLength) {
      setState(() => _phase = _Phase.recap);
    } else {
      _loadNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_phase) {
      _Phase.pick => 'Quick Play',
      _ when _mode == AttemptMode.training => 'Training',
      _ => 'Quick Play • ${ratingLabel(_rating)}',
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
              'No puzzle available around your level right now. '
              'Come back after the solved ones cool down!',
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('How do you want to play?',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () {
              _mode = AttemptMode.ranked;
              _startSession();
            },
            icon: const Icon(Icons.trending_up),
            label: const Text('Ranked'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              _mode = AttemptMode.training;
              _startSession();
            },
            icon: const Icon(Icons.fitness_center),
            label: const Text('Training — no rating'),
          ),
        ],
      ),
    );
  }

  Widget _puzzleBody(BuildContext context) {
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
      toPlay: _phase == _Phase.failed ? _sandboxToPlay : puzzle.toPlay,
      lastMove: _lastMove,
      hintZone: _hintZone,
      marks: engine.marks,
      zoomed: _zoomed,
      tapDirect: _tapDirect,
      onPlay: switch (_phase) {
        _Phase.playing => _onPlay,
        _Phase.failed => _sandboxPlay,
        _ => null,
      },
    );

    final panel = TutorPanel(
      face: face,
      status: _StatusLine(phase: _phase, delta: _lastDelta),
      notes: NotesPanel(description: puzzle.description, notes: _notes),
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_played < sessionLength ? _played + 1 : sessionLength}/$sessionLength'
          '${_effectiveRank == null ? '' : ' • ${rankLabel(_effectiveRank!.round())}'}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            IconButton(
              tooltip: _zoomed ? 'Full board' : 'Zoom region',
              icon: Icon(_zoomed ? Icons.zoom_out_map : Icons.zoom_in_map),
              onPressed: () => setState(() => _zoomed = !_zoomed),
            ),
            if (_phase == _Phase.playing) ...[
              IconButton(
                tooltip: 'Hint (halves the gain)',
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: _hintUsed ? null : _hint,
              ),
              IconButton(
                tooltip: 'Give up',
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => _finish(solved: false),
              ),
            ] else ...[
              if (_phase == _Phase.failed)
                IconButton(
                  tooltip: 'Undo one stone',
                  icon: const Icon(Icons.undo),
                  onPressed: _sandboxHistory.isEmpty ? null : _sandboxUndo,
                ),
              IconButton(
                tooltip: 'Retry (no rating change)',
                icon: const Icon(Icons.replay),
                onPressed: _retry,
              ),
              IconButton(
                tooltip: 'Next',
                icon: const Icon(Icons.arrow_forward),
                onPressed: _next,
              ),
            ],
          ],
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
                      maxHeight: MediaQuery.sizeOf(context).height * 0.5),
                  child: goban,
                ),
              ),
              Expanded(child: Center(child: panel)),
              controls,
            ],
          );
        }
        return Row(
          children: [
            Expanded(
                child: Padding(padding: const EdgeInsets.all(12), child: goban)),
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
    final delta = _rating - _sessionStartRating;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Session done!',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Text('$_solvedCount / $_played solved'),
          if (_mode == AttemptMode.ranked)
            Text(
              'Rating: ${ratingLabel(_sessionStartRating)} → ${ratingLabel(_rating)}'
              ' (${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)})',
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _startSession,
            child: const Text('Play again'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Home'),
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  final _Phase phase;
  final double? delta;

  const _StatusLine({required this.phase, required this.delta});

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (phase) {
      _Phase.solved => (
          'Solved!${delta == null ? '' : ' (+${delta!.toStringAsFixed(1)})'}',
          Colors.green
        ),
      _Phase.failed => (
          'Wrong${delta == null ? '' : ' (${delta!.toStringAsFixed(1)})'}',
          Colors.red
        ),
      _ => ('Your move', Theme.of(context).colorScheme.onSurface),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
