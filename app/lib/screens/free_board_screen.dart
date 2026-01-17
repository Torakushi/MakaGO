import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/user_repository.dart';
import '../domain/free_play.dart';
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../l10n/app_localizations.dart';

class FreeBoardScreen extends StatefulWidget {
  final UserRepository user;

  const FreeBoardScreen({super.key, required this.user});

  @override
  State<FreeBoardScreen> createState() => _FreeBoardScreenState();
}

class _FreeBoardScreenState extends State<FreeBoardScreen> {
  FreeGame? _game;
  int _size = 19;
  FreeRules _rules = FreeRules.chinese;
  double _komi = 7.5;
  bool _tapDirect = false;
  Point<int>? _lastMove;
  final Set<Point<int>> _dead = {};

  @override
  void initState() {
    super.initState();
    widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false)
        .then((v) {
      if (mounted) setState(() => _tapDirect = v);
    });
  }

  void _start() {
    setState(() {
      _game = FreeGame(_size);
      _lastMove = null;
      _dead.clear();
    });
  }

  void _play(Point<int> p) {
    final l10n = AppLocalizations.of(context)!;
    final rejection = _game!.tryPlay(p);
    if (rejection == null) {
      setState(() => _lastMove = p);
      return;
    }
    if (rejection == PlayRejection.occupied) return;
    HapticFeedback.heavyImpact();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(rejection == PlayRejection.ko
            ? l10n.koForbidden
            : l10n.suicideForbidden),
        duration: const Duration(seconds: 1),
      ));
  }

  void _toggleDead(Point<int> p) {
    final (group, _) = _game!.board.groupWithLiberty(p);
    setState(() {
      _dead.containsAll(group) ? _dead.removeAll(group) : _dead.addAll(group);
    });
  }

  void _pass() {
    setState(() {
      _game!.pass();
      _lastMove = null;
    });
  }

  void _undo() {
    setState(() {
      _game!.undo();
      _lastMove = null;
      _dead.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.freeBoard),
        actions: [
          if (_game != null)
            IconButton(
              tooltip: l10n.newGame,
              icon: const Icon(Icons.restart_alt),
              onPressed: () => setState(() => _game = null),
            ),
        ],
      ),
      body: SafeArea(
        child: _game == null ? _setup(context) : _board(context),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(l10n.boardSize, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 9, label: Text('9×9')),
              ButtonSegment(value: 13, label: Text('13×13')),
              ButtonSegment(value: 19, label: Text('19×19')),
            ],
            selected: {_size},
            onSelectionChanged: (s) => setState(() => _size = s.single),
          ),
          const SizedBox(height: 24),
          Text(l10n.rules, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<FreeRules>(
            segments: [
              ButtonSegment(
                  value: FreeRules.chinese, label: Text(l10n.rulesChinese)),
              ButtonSegment(
                  value: FreeRules.japanese, label: Text(l10n.rulesJapanese)),
            ],
            selected: {_rules},
            onSelectionChanged: (s) => setState(() {
              _rules = s.single;
              _komi = _rules == FreeRules.chinese ? 7.5 : 6.5;
            }),
          ),
          const SizedBox(height: 24),
          Text('${l10n.komi}: $_komi',
              style: Theme.of(context).textTheme.titleSmall),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove),
                onPressed: () => setState(() => _komi -= 0.5),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => setState(() => _komi += 0.5),
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow),
            label: Text(l10n.startGame),
          ),
        ],
      ),
    );
  }

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final game = _game!;
    final over = game.over;
    final score = over
        ? game.score(dead: _dead, rules: _rules, komi: _komi)
        : null;

    final goban = GobanView(
      board: game.board,
      toPlay: game.toPlay,
      lastMove: _lastMove,
      zoomed: false,
      tapDirect: _tapDirect,
      onPlay: over ? null : _play,
      onTapStone: over ? _toggleDead : null,
      dimmed: _dead,
      territory: score?.territory ?? const {},
    );

    final status = over
        ? Column(
            children: [
              Text(l10n.markDeadHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(
                l10n.scoreLine(_fmt(score!.black), _fmt(score.white)),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                switch (score.winner) {
                  Stone.black => l10n.blackWinsBy(_fmt(score.margin)),
                  Stone.white => l10n.whiteWinsBy(_fmt(score.margin)),
                  null => l10n.draw,
                },
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          )
        : Column(
            children: [
              Text(
                game.toPlay == Stone.black ? l10n.blackToPlay : l10n.whiteToPlay,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (game.passes == 1)
                Text(
                  game.toPlay == Stone.black
                      ? l10n.whitePassed
                      : l10n.blackPassed,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              Text(
                '⚫ ${game.blackPrisoners}   ⚪ ${game.whitePrisoners}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );

    final controls = Wrap(
      alignment: WrapAlignment.center,
      children: [
        IconButton(
          tooltip: l10n.undoOneStone,
          icon: const Icon(Icons.undo),
          onPressed: game.canUndo ? _undo : null,
        ),
        if (!over)
          IconButton(
            tooltip: l10n.pass,
            icon: const Icon(Icons.skip_next),
            onPressed: _pass,
          ),
        if (over)
          IconButton(
            tooltip: l10n.newGame,
            icon: const Icon(Icons.restart_alt),
            onPressed: () => setState(() => _game = null),
          ),
      ],
    );

    return OrientationBuilder(
      builder: (context, orientation) {
        if (orientation == Orientation.portrait) {
          return Column(
            children: [
              Padding(padding: const EdgeInsets.all(12), child: goban),
              Expanded(child: Center(child: status)),
              controls,
            ],
          );
        }
        return Row(
          children: [
            Expanded(
                child: Padding(padding: const EdgeInsets.all(12), child: goban)),
            SizedBox(
              width: 220,
              child: Column(
                children: [
                  Expanded(child: Center(child: status)),
                  controls,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';
}
