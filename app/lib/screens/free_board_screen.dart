import 'dart:io';
import 'dart:math';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/katago_network.dart';
import '../data/user_repository.dart';
import '../domain/free_play.dart';
import '../domain/maka_bot.dart';
import '../domain/rating.dart';
import '../engine/katago_client.dart';
import '../engine/katago_process.dart';
import '../engine/move_tree.dart';
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../widgets/display_sheet.dart';
import '../widgets/mascot.dart';
import '../l10n/app_localizations.dart';

class FreeBoardScreen extends StatefulWidget {
  final UserRepository user;
  // tests hand a fake client in, the engine and network checks are skipped
  final KatagoClient? testClient;
  // lets a test walk the missing-network path with the fake client
  final bool testNetworkMissing;

  const FreeBoardScreen({
    super.key,
    required this.user,
    this.testClient,
    this.testNetworkMissing = false,
  });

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

  String? _enginePath;
  String? _networkPath;
  String _depth = 'normal';
  bool _benchDone = false;
  final _rng = Random();

  bool _vsBot = false;
  int _colorChoice = 0; // player plays 0 black, 1 white, 2 random
  bool _friendly = false;
  int? _overrideRank;
  Stone _botColor = Stone.white;
  double _makaRating = 15;
  int _makaGames = 0;
  bool _showMascot = true;
  bool _botThinking = false;
  bool _calibrating = false;
  bool _decalNotified = false;
  bool _resultRecorded = false;
  MascotFace? _makaFace;
  String Function(AppLocalizations)? _makaLine;
  KatagoClient? _client;
  bool _analysisOn = false;
  bool _analysisBusy = false;
  AnalysisResult? _analysis;
  int _analysisSeq = 0;

  @override
  void initState() {
    super.initState();
    widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false)
        .then((v) {
          if (mounted) setState(() => _tapDirect = v);
        });
    _restoreSetup();
    _initAnalysis();
    widget.user.stringSetting(UserRepository.settingAnalysisDepth).then((v) {
      if (mounted && v != null) setState(() => _depth = v);
    });
    widget.user.stringSetting(UserRepository.kvAnalysisBench).then((v) {
      if (v != null) _benchDone = true;
    });
    _loadMaka();
    _maybeShowIntro();
  }

  Future<void> _maybeShowIntro() async {
    final seen = await widget.user.boolSetting(
      UserRepository.kvFreeIntroSeen,
      fallback: false,
    );
    if (seen || !mounted) return;
    widget.user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showIntro();
    });
  }

  // the setup options need a word of explanation the first time, swipe
  // through them or skip
  Future<void> _showIntro() async {
    final l10n = AppLocalizations.of(context)!;
    // each page shows an inert copy of the control it talks about
    final pages = <(String, String, Widget?)>[
      (l10n.freeIntroBoardTitle, l10n.freeIntroBoardBody, null),
      (
        l10n.freeIntroMakaTitle,
        l10n.freeIntroMakaBody,
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(l10n.opponentHuman)),
            const ButtonSegment(value: true, label: Text('Maka')),
          ],
          selected: const {true},
          onSelectionChanged: (_) {},
        ),
      ),
      (
        l10n.freeIntroFriendlyTitle,
        l10n.freeIntroFriendlyBody,
        FilterChip(
          label: Text(l10n.friendlyGame),
          selected: true,
          onSelected: (_) {},
        ),
      ),
      (
        l10n.freeIntroAnalysisTitle,
        l10n.freeIntroAnalysisBody,
        OutlinedButton.icon(
          icon: const Icon(Icons.insights),
          label: Text(l10n.analyse),
          onPressed: () {},
        ),
      ),
    ];
    final controller = PageController();
    var page = 0;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 250,
                  child: PageView(
                    controller: controller,
                    onPageChanged: (i) => setSheetState(() => page = i),
                    children: [
                      for (final (title, body, visual) in pages)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              body,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            if (visual != null) ...[
                              const SizedBox(height: 16),
                              Center(child: IgnorePointer(child: visual)),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(
                          Icons.circle,
                          size: 8,
                          color: i == page
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.skipAction),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (page == pages.length - 1) {
                          Navigator.pop(context);
                          return;
                        }
                        controller.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      },
                      child: Text(
                        page == pages.length - 1 ? l10n.letsGo : l10n.next,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _loadMaka() async {
    final rating = await widget.user.stringSetting(UserRepository.kvMakaRating);
    final games = await widget.user.stringSetting(UserRepository.kvMakaGames);
    final mascot = await widget.user.boolSetting(
      UserRepository.settingShowMascot,
      fallback: true,
    );
    // her first game starts at the player's own level
    final seed = rating == null ? await widget.user.rating() : null;
    if (!mounted) return;
    setState(() {
      _makaRating = double.tryParse(rating ?? '') ?? seed ?? 15;
      _makaGames = int.tryParse(games ?? '') ?? 0;
      _showMascot = mascot;
    });
  }

  int get _botRank => _overrideRank ?? _makaRating.round();

  Future<void> _initAnalysis() async {
    if (widget.testClient != null) {
      setState(() {
        _enginePath = 'test';
        _networkPath = widget.testNetworkMissing ? null : 'test';
      });
      return;
    }
    final engine = await engineBinaryPath();
    if (engine == null || !mounted) return;
    final network = scanNetwork(await getApplicationDocumentsDirectory());
    if (!mounted) return;
    setState(() {
      _enginePath = engine;
      _networkPath = network?.path;
    });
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
    _stopAnalysis();
    _disposeClient();
    _zoom.dispose();
    super.dispose();
  }

  void _start() {
    widget.user.setStringSetting(
      UserRepository.kvFreeSetup,
      '$_size,${_rules.name},$_komi',
    );
    if (_vsBot && _networkGone()) {
      setState(() => _networkPath = null);
      _networkSheet();
      return;
    }
    setState(() {
      _game = FreeGame(_size);
      _lastMove = null;
      _dead.clear();
      _analysis = null;
      _zoom.value = Matrix4.identity();
      _botColor = switch (_colorChoice) {
        0 => Stone.white,
        1 => Stone.black,
        _ => _rng.nextBool() ? Stone.black : Stone.white,
      };
      _calibrating = _vsBot && !_friendly && _overrideRank == null;
      _decalNotified = false;
      _resultRecorded = false;
      _makaFace = _vsBot ? MascotFace.neutral : null;
      _makaLine = _vsBot ? ((l10n) => l10n.makaStartLine) : null;
      _botThinking = false;
    });
    if (_vsBot && _botColor == Stone.black) _botTurn();
  }

  void _stopAnalysis() {
    _analysisSeq++;
    _analysisOn = false;
    _analysisBusy = false;
    _analysis = null;
  }

  void _disposeClient() {
    _client?.dispose();
    _client = null;
  }

  void _closeGame() {
    setState(() {
      _stopAnalysis();
      _disposeClient();
      _botThinking = false;
      _game = null;
    });
  }

  int get _visits => switch (_depth) {
    'fast' => 50,
    'deep' => 800,
    _ => 200,
  };

  void _setDepth(String depth) {
    widget.user.setStringSetting(UserRepository.settingAnalysisDepth, depth);
    setState(() => _depth = depth);
    if (_analysisOn && !_botThinking) _analyse();
  }

  KatagoClient _ensureClient() => _client ??=
      widget.testClient ??
      KatagoClient(
        ProcessTransport(binary: _enginePath!, networkPath: _networkPath!),
      );

  Future<void> _analyse() async {
    final game = _game;
    if (game == null) return;
    final seq = ++_analysisSeq;
    setState(() => _analysisBusy = true);
    final started = DateTime.now();
    final result = await _ensureClient().analyse(
      board: game.board,
      toPlay: game.toPlay,
      rules: _rules.name,
      komi: _komi,
      maxVisits: _visits,
      includeOwnership: false,
    );
    if (!mounted || seq != _analysisSeq) return;
    if (result == null) {
      final l10n = AppLocalizations.of(context)!;
      setState(() => _stopAnalysis());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.analysisFailed)));
      return;
    }
    _recordBench(DateTime.now().difference(started).inMilliseconds);
    setState(() {
      _analysisBusy = false;
      _analysis = result;
    });
  }

  // the first real query is the benchmark: a slow phone gets the fast
  // default, the user stays free to raise it
  Future<void> _recordBench(int ms) async {
    if (_benchDone) return;
    _benchDone = true;
    await widget.user.setStringSetting(UserRepository.kvAnalysisBench, '$ms');
    final depth = await widget.user.stringSetting(
      UserRepository.settingAnalysisDepth,
    );
    if (depthForMs(ms) == 'fast' && depth == null) {
      await widget.user.setStringSetting(
        UserRepository.settingAnalysisDepth,
        'fast',
      );
      if (mounted) setState(() => _depth = 'fast');
    }
  }

  // the settings screen can delete the network while this screen sits
  // behind, so the path is checked again at start time
  bool _networkGone() {
    final path = _networkPath;
    if (path == null) return true;
    if (widget.testClient != null) return false;
    return !File(path).existsSync();
  }

  void _toggleAnalysis() {
    if (_networkGone()) {
      setState(() => _networkPath = null);
      _networkSheet();
      return;
    }
    if (_analysisOn) {
      setState(() => _stopAnalysis());
      if (!_vsBot) _disposeClient();
      return;
    }
    _startAnalysis();
  }

  Future<void> _startAnalysis() async {
    if (_vsBot && _game != null && !_game!.over) {
      if (!await _confirmDropCalibration()) return;
      if (!mounted) return;
    }
    setState(() => _analysisOn = true);
    _analyse();
  }

  Future<void> _markDeadWithAi() async {
    final game = _game;
    if (game == null) return;
    if (_networkGone()) {
      setState(() => _networkPath = null);
      _networkSheet();
      return;
    }
    final seq = ++_analysisSeq;
    setState(() => _analysisBusy = true);
    final result = await _ensureClient().analyse(
      board: game.board,
      toPlay: game.toPlay,
      rules: _rules.name,
      komi: _komi,
      maxVisits: _visits,
    );
    if (!mounted || seq != _analysisSeq) return;
    setState(() {
      _analysisBusy = false;
      if (result != null) {
        _dead
          ..clear()
          ..addAll(deadStones(game.board, result.ownership));
      }
    });
  }

  // undo and analysis make the game say nothing about her level, the
  // player confirms before the first one
  Future<bool> _confirmDropCalibration() async {
    if (!_calibrating) return true;
    if (_decalNotified) {
      _calibrating = false;
      return true;
    }
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.makaNotCounting),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    _decalNotified = true;
    _calibrating = false;
    return true;
  }

  Future<void> _botTurn() async {
    final game = _game;
    if (game == null || game.over || !_vsBot || game.toPlay != _botColor) {
      return;
    }
    // owning the seq keeps a cancelled analysis query from reading its
    // null as an engine death
    _analysisSeq++;
    setState(() => _botThinking = true);
    final rank = _botRank;
    final result = await _ensureClient().analyse(
      board: game.board,
      toPlay: game.toPlay,
      rules: _rules.name,
      komi: _komi,
      maxVisits: botVisits(rank),
      includeOwnership: false,
      includePolicy: true,
    );
    if (!mounted) return;
    if (_game != game) {
      _botThinking = false;
      return;
    }
    if (result == null) {
      final l10n = AppLocalizations.of(context)!;
      setState(() => _botThinking = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.analysisFailed)));
      return;
    }
    // an undo can have taken the turn back while the query was out
    if (game.over || game.toPlay != _botColor) {
      setState(() => _botThinking = false);
      return;
    }
    final refused = <Point<int>>{};
    Point<int>? move = pickBotMove(
      result,
      rank,
      _rng,
      width: game.board.width,
      height: game.board.height,
      refused: refused,
    );
    var playerBefore = _playerPrisoners(game);
    while (move != null && game.tryPlay(move) != null) {
      refused.add(move);
      if (refused.length > 40) {
        move = null;
        break;
      }
      move = pickBotMove(
        result,
        rank,
        _rng,
        width: game.board.width,
        height: game.board.height,
        refused: refused,
      );
    }
    if (move == null) {
      setState(() {
        game.pass();
        _lastMove = null;
        _botThinking = false;
      });
      _maybeRecordEnd();
      if (_analysisOn && !game.over) _analyse();
      return;
    }
    final captured = _playerPrisoners(game) - playerBefore;
    setState(() {
      _lastMove = move;
      _botThinking = false;
      if (captured >= 2) {
        _makaFace = MascotFace.happy;
        _makaLine = (l10n) => l10n.makaCaptureLine;
      }
    });
    if (_analysisOn) _analyse();
  }

  int _botPrisoners(FreeGame game) =>
      _botColor == Stone.white ? game.blackPrisoners : game.whitePrisoners;

  int _playerPrisoners(FreeGame game) =>
      _botColor == Stone.white ? game.whitePrisoners : game.blackPrisoners;

  // her level only moves on a finished serious game. The result is scored
  // by the engine itself so nobody has to mark the dead stones first
  Future<void> _maybeRecordEnd() async {
    final game = _game;
    if (game == null || !game.over || !_vsBot || _resultRecorded) return;
    _resultRecorded = true;
    setState(() {
      _makaFace = MascotFace.neutral;
      _makaLine = null;
    });
    if (!_calibrating) return;
    // the busy flag keeps the ai-dead-stones button from cancelling this
    _analysisSeq++;
    setState(() => _analysisBusy = true);
    final result = await _ensureClient().analyse(
      board: game.board,
      toPlay: game.toPlay,
      rules: _rules.name,
      komi: _komi,
      maxVisits: 200,
    );
    if (mounted && _game == game) setState(() => _analysisBusy = false);
    if (!mounted || _game != game || result == null) return;
    final dead = deadStones(game.board, result.ownership);
    final score = game.score(dead: dead, rules: _rules, komi: _komi);
    final winner = score.winner;
    if (winner == null) return;
    final makaWon = winner == _botColor;
    final next = updatedMakaRating(_makaRating, _makaGames, makaWon: makaWon);
    await widget.user.setStringSetting(UserRepository.kvMakaRating, '$next');
    await widget.user.setStringSetting(
      UserRepository.kvMakaGames,
      '${_makaGames + 1}',
    );
    if (!mounted) return;
    setState(() {
      _makaRating = next;
      _makaGames += 1;
      _makaFace = makaWon ? MascotFace.happy : MascotFace.sad;
      _makaLine = makaWon
          ? (l10n) => l10n.makaWinLine
          : (l10n) => l10n.makaLossLine;
    });
  }

  Future<void> _networkSheet() async {
    final l10n = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.networkMissingTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(l10n.networkMissingBody),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.open_in_browser),
                label: Text(l10n.downloadAction),
                onPressed: () => launchUrl(
                  Uri.parse('https://github.com/Torakushi/MakaGO/releases'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.file_open_outlined),
                label: Text(l10n.importNetwork),
                onPressed: () {
                  Navigator.pop(context);
                  _importNetwork();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _importNetwork() async {
    final l10n = AppLocalizations.of(context)!;
    final file = await openFile(acceptedTypeGroups: [networkTypeGroup]);
    if (file == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final net = await importNetworkBytes(dir, await file.readAsBytes());
      if (!mounted) return;
      setState(() => _networkPath = '${dir.path}/${net.fileName}');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.networkInstalled(net.label))));
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.notANetwork)));
    }
  }

  void _play(Point<int> p) {
    final l10n = AppLocalizations.of(context)!;
    final game = _game!;
    final botBefore = _vsBot ? _botPrisoners(game) : 0;
    final rejection = game.tryPlay(p);
    if (rejection == null) {
      final captured = _vsBot ? _botPrisoners(game) - botBefore : 0;
      setState(() {
        _lastMove = p;
        if (captured >= 2) {
          _makaFace = MascotFace.surprised;
          _makaLine = (l10n) => l10n.makaLostStonesLine;
        }
      });
      if (_vsBot) {
        _botTurn();
      } else if (_analysisOn) {
        _analyse();
      }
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
    if (_game!.over) {
      _maybeRecordEnd();
      return;
    }
    if (_vsBot) {
      _botTurn();
    } else if (_analysisOn) {
      _analyse();
    }
  }

  Future<void> _undo() async {
    final game = _game!;
    if (_vsBot && !await _confirmDropCalibration()) return;
    if (!mounted || _game != game) return;
    setState(() {
      game.undo();
      // against the bot one undo takes back the exchange, not half of it
      if (_vsBot && game.canUndo && game.toPlay == _botColor) game.undo();
      _lastMove = null;
      _dead.clear();
    });
    // undoing her opening move leaves her the turn, she plays again
    if (_vsBot && game.toPlay == _botColor) {
      _botTurn();
    } else if (_analysisOn) {
      _analyse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.freeBoard),
        actions: [
          if (_game == null)
            IconButton(
              tooltip: l10n.freeIntroBoardTitle,
              icon: const Icon(Icons.help_outline),
              onPressed: _showIntro,
            ),
          IconButton(
            tooltip: l10n.display,
            icon: const Icon(Icons.tune),
            onPressed: () => showDisplaySheet(context, user: widget.user),
          ),
          if (_game != null)
            IconButton(
              tooltip: l10n.newGame,
              icon: const Icon(Icons.restart_alt),
              onPressed: _closeGame,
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
        if (_enginePath != null) ...[
          const SizedBox(height: 24),
          Text(l10n.opponent, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(l10n.opponentHuman)),
              const ButtonSegment(value: true, label: Text('Maka')),
            ],
            selected: {_vsBot},
            onSelectionChanged: (v) => setState(() => _vsBot = v.single),
          ),
          if (_vsBot) ...[
            const SizedBox(height: 16),
            Text(l10n.yourColor, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(l10n.colorBlack)),
                ButtonSegment(value: 1, label: Text(l10n.colorWhite)),
                ButtonSegment(value: 2, label: Text(l10n.colorRandom)),
              ],
              selected: {_colorChoice},
              onSelectionChanged: (v) =>
                  setState(() => _colorChoice = v.single),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.makaStrength,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(width: 12),
                DropdownButton<int?>(
                  value: _overrideRank,
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(
                        l10n.makaAuto(rankLabel(_makaRating.round())),
                      ),
                    ),
                    for (final rank in const [5, 10, 15, 20, 25, 29, 30, 32])
                      DropdownMenuItem(
                        value: rank,
                        child: Text(rankLabel(rank)),
                      ),
                  ],
                  onChanged: (v) => setState(() => _overrideRank = v),
                ),
              ],
            ),
            FilterChip(
              label: Text(l10n.friendlyGame),
              tooltip: l10n.friendlyGameHint,
              selected: _friendly,
              onSelected: (v) => setState(() => _friendly = v),
            ),
          ],
        ],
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
        onPlay: over || (_vsBot && (game.toPlay == _botColor || _botThinking))
            ? null
            : _play,
        onTapStone: over ? _toggleDead : null,
        dimmed: _dead,
        territory: score?.territory ?? const {},
        marks: [
          if (_analysisOn && !over && _analysis != null)
            for (final (i, m) in _analysis!.bestMoves.indexed)
              BoardMark(m.point, const ['A', 'B', 'C'][i]),
        ],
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

    final botTurn =
        _vsBot && !over && (game.toPlay == _botColor || _botThinking);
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
          onPressed: game.canUndo && !botTurn ? _undo : null,
        ),
        if (!over)
          OutlinedButton.icon(
            icon: const Icon(Icons.skip_next),
            label: Text(l10n.pass),
            onPressed: botTurn ? null : _pass,
          ),
        if (!over && _enginePath != null)
          _analysisOn
              ? FilledButton.tonalIcon(
                  icon: const Icon(Icons.insights),
                  label: Text(l10n.analyse),
                  onPressed: botTurn ? null : _toggleAnalysis,
                )
              : OutlinedButton.icon(
                  icon: const Icon(Icons.insights),
                  label: Text(l10n.analyse),
                  onPressed: botTurn ? null : _toggleAnalysis,
                ),
        if (over && _enginePath != null)
          OutlinedButton.icon(
            icon: const Icon(Icons.auto_fix_high),
            label: Text(l10n.aiDeadStones),
            onPressed: _analysisBusy ? null : _markDeadWithAi,
          ),
        if (over)
          FilledButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: Text(l10n.newGame),
            onPressed: _closeGame,
          ),
      ],
    );

    final panel = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          status,
          if (_vsBot && _botThinking) ...[
            const SizedBox(height: 4),
            Text(
              l10n.makaThinking,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (_analysisOn && !over) ...[
            const SizedBox(height: 8),
            _analysisPanel(context),
          ],
          if (over && _analysisBusy) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 12),
          controls,
          if (_vsBot && _showMascot && _makaFace != null && _makaLine != null)
            TutorPanel(
              face: _makaFace,
              mascotSize: 56,
              status: Text(
                'Maka (${ratingLabel(_overrideRank?.toDouble() ?? _makaRating)})'
                ' · ${_botColor == Stone.black ? l10n.colorBlack : l10n.colorWhite}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              notes: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_makaLine!(l10n)),
              ),
            ),
        ],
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

  // winrate and lead come from black's side, shown in the B+/W+ convention
  Widget _analysisPanel(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final depthPicker = SegmentedButton<String>(
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: [
        ButtonSegment(value: 'fast', label: Text(l10n.depthFast)),
        ButtonSegment(value: 'normal', label: Text(l10n.depthNormal)),
        ButtonSegment(value: 'deep', label: Text(l10n.depthDeep)),
      ],
      selected: {_depth},
      onSelectionChanged: (v) => _setDepth(v.single),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _analysisReading(context),
        const SizedBox(height: 8),
        depthPicker,
      ],
    );
  }

  Widget _analysisReading(BuildContext context) {
    final result = _analysis;
    if (result == null || _analysisBusy) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: LinearProgressIndicator(),
      );
    }
    final lead = result.scoreLead;
    final leadText = lead >= 0
        ? 'B+${lead.toStringAsFixed(1)}'
        : 'W+${(-lead).toStringAsFixed(1)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: result.winrate,
              minHeight: 8,
              color: Colors.black,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '⚫ ${(result.winrate * 100).round()}%  ·  $leadText',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : '$v';
}
