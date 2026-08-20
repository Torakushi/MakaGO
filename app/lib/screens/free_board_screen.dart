import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/user_repository.dart';
import '../domain/free_play.dart';
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../widgets/display_sheet.dart';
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
  final _zoom = TransformationController();

  @override
  void initState() {
    super.initState();
    widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false)
        .then((v) {
          if (mounted) setState(() => _tapDirect = v);
        });
    _restoreSetup();
  }

  // the setup of the last game, so a 9x9 japanese player picks it once
  Future<void> _restoreSetup() async {
    final saved = await widget.user.stringSetting(UserRepository.kvFreeSetup);
    if (saved == null || !mounted) return;
    final parts = saved.split(',');
    if (parts.length != 3) return;
    final size = int.tryParse(parts[0]);
    final komi = double.tryParse(parts[2]);
    if (size == null || komi == null) return;
    setState(() {
      _size = size;
      _rules = parts[1] == 'japanese' ? FreeRules.japanese : FreeRules.chinese;
      _komi = komi;
    });
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _start() {
    widget.user.setStringSetting(
      UserRepository.kvFreeSetup,
      '$_size,${_rules.name},$_komi',
    );
    setState(() {
      _game = FreeGame(_size);
      _lastMove = null;
      _dead.clear();
      _zoom.value = Matrix4.identity();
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
      ..showSnackBar(
        SnackBar(
          content: Text(
            rejection == PlayRejection.ko
                ? l10n.koForbidden
                : l10n.suicideForbidden,
          ),
          duration: const Duration(seconds: 3),
        ),
      );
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
          IconButton(
            tooltip: l10n.display,
            icon: const Icon(Icons.tune),
            onPressed: () => showDisplaySheet(context, user: widget.user),
          ),
          if (_game != null)
            IconButton(
              tooltip: l10n.newGame,
              icon: const Icon(Icons.restart_alt),
              onPressed: () => setState(() => _game = null),
            ),
        ],
      ),
      body: SafeArea(child: _game == null ? _setup(context) : _board(context)),
    );
  }

  Widget _setup(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final form = Column(
      mainAxisSize: MainAxisSize.min,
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
              value: FreeRules.chinese,
              label: Text(l10n.rulesChinese),
            ),
            ButtonSegment(
              value: FreeRules.japanese,
              label: Text(l10n.rulesJapanese),
            ),
          ],
          selected: {_rules},
          onSelectionChanged: (s) => setState(() {
            _rules = s.single;
            _komi = _rules == FreeRules.chinese ? 7.5 : 6.5;
          }),
        ),
        const SizedBox(height: 24),
        Text(
          '${l10n.komi}: $_komi',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.komiDown,
              icon: const Icon(Icons.remove),
              onPressed: () => setState(() => _komi -= 0.5),
            ),
            IconButton(
              tooltip: l10n.komiUp,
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
    );
    return _scrollCentered(form);
  }

  // keeps the block centered on a tall screen and scrollable on a short one
  Widget _scrollCentered(Widget child) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight - 24),
        child: Center(child: child),
      ),
    ),
  );

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final game = _game!;
    final over = game.over;
    final score = over
        ? game.score(dead: _dead, rules: _rules, komi: _komi)
        : null;

    // pinch to zoom a corner, the board itself never moves
    final goban = InteractiveViewer(
      transformationController: _zoom,
      maxScale: 4,
      clipBehavior: Clip.hardEdge,
      child: GobanView(
        board: game.board,
        toPlay: game.toPlay,
        lastMove: _lastMove,
        zoomed: false,
        tapDirect: _tapDirect,
        onPlay: over ? null : _play,
        onTapStone: over ? _toggleDead : null,
        dimmed: _dead,
        territory: score?.territory ?? const {},
      ),
    );

    final status = over
        ? Column(
            children: [
              Text(
                l10n.markDeadHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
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
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          )
        : _running(context, l10n, game);

    final controls = Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        ValueListenableBuilder<Matrix4>(
          valueListenable: _zoom,
          builder: (context, m, _) => m.getMaxScaleOnAxis() <= 1.01
              ? const SizedBox.shrink()
              : OutlinedButton.icon(
                  icon: const Icon(Icons.zoom_out_map),
                  label: Text(l10n.resetView),
                  onPressed: () => _zoom.value = Matrix4.identity(),
                ),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.undo),
          label: Text(l10n.undo),
          onPressed: game.canUndo ? _undo : null,
        ),
        if (!over)
          OutlinedButton.icon(
            icon: const Icon(Icons.skip_next),
            label: Text(l10n.pass),
            onPressed: _pass,
          ),
        if (over)
          FilledButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: Text(l10n.newGame),
            onPressed: () => setState(() => _game = null),
          ),
      ],
    );

    // one slot under the board: status now, an analysis panel later
    final panel = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [status, const SizedBox(height: 12), controls],
      ),
    );

    return OrientationBuilder(
      builder: (context, orientation) {
        if (orientation == Orientation.portrait) {
          return _scrollCentered(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(padding: const EdgeInsets.all(12), child: goban),
                panel,
              ],
            ),
          );
        }
        return Row(
          children: [
            Expanded(
              child: Padding(padding: const EdgeInsets.all(12), child: goban),
            ),
            SizedBox(width: 260, child: _scrollCentered(panel)),
          ],
        );
      },
    );
  }

  // only fully enclosed regions count, it stays near zero at the start.
  // with one colour missing the whole board counts for the other one, which
  // reads as a landslide on move three, wait for both
  Widget _running(BuildContext context, AppLocalizations l10n, FreeGame game) {
    final estimate = game.score(dead: const {}, rules: _rules, komi: _komi);
    final bothOnBoard = game.board.stones.values.toSet().length == 2;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          game.toPlay == Stone.black ? l10n.blackToPlay : l10n.whiteToPlay,
          style: text.titleMedium,
        ),
        if (game.passes == 1)
          Text(
            game.toPlay == Stone.black ? l10n.whitePassed : l10n.blackPassed,
            style: text.bodySmall,
          ),
        const SizedBox(height: 4),
        Text(
          '${l10n.moveNumber(game.moveNumber)}  ·  '
          '⚫ ${game.blackPrisoners}  ⚪ ${game.whitePrisoners}',
          style: text.bodySmall,
        ),
        if (bothOnBoard)
          Text(
            l10n.estimateLine(_fmt(estimate.black), _fmt(estimate.white)),
            style: text.bodySmall,
          ),
        Text(
          '${_rules == FreeRules.chinese ? l10n.rulesChinese : l10n.rulesJapanese}'
          '  ·  ${l10n.komi} $_komi',
          style: text.bodySmall,
        ),
      ],
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';
}
