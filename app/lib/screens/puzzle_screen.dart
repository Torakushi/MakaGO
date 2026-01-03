import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../engine/puzzle_engine.dart';
import '../domain/attempt_clock.dart';
import '../domain/rating.dart' show rankLabel;
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../widgets/mascot.dart';
import '../widgets/notes_panel.dart';

enum _Phase { playing, solved, failed }

class PuzzleScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final List<int> playlist;
  final int index;
  final AttemptMode mode;

  const PuzzleScreen({
    super.key,
    required this.repo,
    required this.user,
    required this.playlist,
    this.index = 0,
    this.mode = AttemptMode.browse,
  });

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  Puzzle? _puzzle;
  PuzzleEngine? _engine;
  _Phase _phase = _Phase.playing;
  Point<int>? _lastMove;
  bool _zoomed = true;
  bool _tapDirect = false;
  bool _showMascot = true;
  Timer? _replayTimer;
  List<String> _notes = [];
  final AttemptClock _clock = AttemptClock();

  int get _puzzleId => widget.playlist[widget.index];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replayTimer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _replayTimer?.cancel();
    _tapDirect = await widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false);
    _showMascot = await widget.user
        .boolSetting(UserRepository.settingShowMascot, fallback: true);
    final puzzle = await widget.repo.puzzle(_puzzleId);
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
      _engine = PuzzleEngine(
        root: puzzle.root,
        board: puzzle.board,
        playerColor: puzzle.toPlay,
      );
      _phase = _Phase.playing;
      _lastMove = null;
      _notes = [];
    });
    _clock.restart();
  }

  void _onPlay(Point<int> p) {
    final engine = _engine!;
    final result = engine.play(p);
    setState(() {
      _lastMove = result.replies.isEmpty ? p : result.replies.last.$1;
      _notes = [..._notes, ...result.notes];
      switch (result.outcome) {
        case PlayOutcome.solved:
          _phase = _Phase.solved;
          HapticFeedback.mediumImpact();
          widget.user.recordAttempt(_puzzleId,
              solved: true, mode: widget.mode, durationMs: _clock.stop());
        case PlayOutcome.wrong:
          _phase = _Phase.failed;
          HapticFeedback.heavyImpact();
          widget.user.recordAttempt(_puzzleId,
              solved: false, mode: widget.mode, durationMs: _clock.stop());
        case PlayOutcome.advanced:
          break;
      }
    });
  }

  void _showSolution() {
    final engine = _engine!;
    final moves = engine.solution();
    var i = 0;
    _replayTimer?.cancel();
    _replayTimer = Timer.periodic(const Duration(milliseconds: 600), (t) {
      if (!mounted || i >= moves.length) {
        t.cancel();
        return;
      }
      final (point, color) = moves[i++];
      setState(() {
        engine.board = engine.board.place(point, color);
        _lastMove = point;
      });
    });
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
            mode: widget.mode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final puzzle = _puzzle;
    final engine = _engine;
    if (puzzle == null || engine == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final goban = GobanView(
      board: engine.board,
      toPlay: puzzle.toPlay,
      lastMove: _lastMove,
      zoomed: _zoomed,
      tapDirect: _tapDirect,
      onPlay: _phase == _Phase.playing ? _onPlay : null,
    );

    final hasNext = widget.index + 1 < widget.playlist.length;
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StatusBanner(
          phase: _phase,
          toPlay: puzzle.toPlay,
          face: !_showMascot
              ? null
              : switch (_phase) {
                  _Phase.solved => MascotFace.happy,
                  _Phase.failed => MascotFace.sad,
                  _Phase.playing => widget.mode == AttemptMode.learn
                      ? MascotFace.teaching2
                      : null,
                },
        ),
        NotesPanel(description: puzzle.description, notes: _notes),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            IconButton(
              tooltip: _zoomed ? 'Full board' : 'Zoom region',
              icon: Icon(_zoomed ? Icons.zoom_out_map : Icons.zoom_in_map),
              onPressed: () => setState(() => _zoomed = !_zoomed),
            ),
            IconButton(
              tooltip: 'Retry',
              icon: const Icon(Icons.replay),
              onPressed: _load,
            ),
            if (_phase == _Phase.failed)
              IconButton(
                tooltip: 'Show solution',
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: _showSolution,
              ),
            if (hasNext && _phase != _Phase.playing)
              IconButton(
                tooltip: 'Next puzzle',
                icon: const Icon(Icons.arrow_forward),
                onPressed: () => _goTo(widget.index + 1),
              ),
          ],
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(puzzle.rank == null
            ? puzzle.name
            : '${puzzle.name} • ${rankLabel(puzzle.rank!)}'),
      ),
      body: SafeArea(
        child: OrientationBuilder(
          builder: (context, orientation) {
            if (orientation == Orientation.portrait) {
              return Column(
                children: [
                  Padding(padding: const EdgeInsets.all(12), child: goban),
                  controls,
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                    child:
                        Padding(padding: const EdgeInsets.all(12), child: goban)),
                SizedBox(width: 220, child: controls),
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
  final MascotFace? face;

  const _StatusBanner(
      {required this.phase, required this.toPlay, this.face});

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (phase) {
      _Phase.playing => (
          '${toPlay == Stone.black ? 'Black' : 'White'} to play',
          Theme.of(context).colorScheme.onSurface
        ),
      _Phase.solved => ('Solved!', Colors.green),
      _Phase.failed => ('Wrong, try again', Colors.red),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (face != null) ...[
            MascotAvatar(face: face!, size: 36),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
