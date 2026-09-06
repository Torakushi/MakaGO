import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../goban/board.dart';

// GTP columns skip the letter I, rows count from the bottom
const _cols = 'ABCDEFGHJKLMNOPQRST';

String gtpVertex(Point<int> p, int height) => '${_cols[p.x]}${height - p.y}';

Point<int>? parseGtpVertex(String v, int height) {
  if (v == 'pass') return null;
  return Point(_cols.indexOf(v[0]), height - int.parse(v.substring(1)));
}

class AnalysisMove {
  final Point<int> point;
  final double winrate;
  final double scoreLead;

  const AnalysisMove(this.point, this.winrate, this.scoreLead);
}

// winrate and scoreLead are from black's point of view, ownership is one
// value per point in reading order (top row first), black positive
class AnalysisResult {
  final double winrate;
  final double scoreLead;
  final List<AnalysisMove> bestMoves;
  final List<double> ownership;
  // raw net priors, width*height then pass, negative on an illegal point
  final List<double> policy;

  const AnalysisResult(
    this.winrate,
    this.scoreLead,
    this.bestMoves,
    this.ownership, [
    this.policy = const [],
  ]);
}

int depthVisits(String depth) => switch (depth) {
  'fast' => 50,
  'deep' => 800,
  _ => 200,
};

Map<String, Object> buildQuery({
  required String id,
  required Board board,
  required Stone toPlay,
  required String rules,
  required double komi,
  required int maxVisits,
  bool includeOwnership = true,
  bool includePolicy = false,
  List<Point<int>> avoid = const [],
}) => {
  'id': id,
  'initialStones': [
    for (final e in board.stones.entries)
      [e.value == Stone.black ? 'B' : 'W', gtpVertex(e.key, board.height)],
  ],
  'moves': const <Object>[],
  'initialPlayer': toPlay == Stone.black ? 'B' : 'W',
  'rules': rules,
  'komi': komi,
  'boardXSize': board.width,
  'boardYSize': board.height,
  'includeOwnership': includeOwnership,
  'includePolicy': includePolicy,
  'maxVisits': maxVisits,
  if (avoid.isNotEmpty)
    'avoidMoves': [
      for (final player in const ['B', 'W'])
        {
          'player': player,
          'moves': [for (final p in avoid) gtpVertex(p, board.height)],
          'untilDepth': 50,
        },
    ],
};

AnalysisResult parseResult(Map<String, dynamic> json, int height) {
  final root = json['rootInfo'] as Map<String, dynamic>;
  final infos = (json['moveInfos'] as List).cast<Map<String, dynamic>>()
    ..sort((a, b) => (a['order'] as num).compareTo(b['order'] as num));
  final moves = <AnalysisMove>[];
  for (final info in infos) {
    final p = parseGtpVertex(info['move'] as String, height);
    if (p == null) continue;
    moves.add(
      AnalysisMove(
        p,
        (info['winrate'] as num).toDouble(),
        (info['scoreLead'] as num).toDouble(),
      ),
    );
    if (moves.length == 3) break;
  }
  return AnalysisResult(
    (root['winrate'] as num).toDouble(),
    (root['scoreLead'] as num).toDouble(),
    moves,
    [for (final v in (json['ownership'] as List? ?? [])) (v as num).toDouble()],
    [for (final v in (json['policy'] as List? ?? [])) (v as num).toDouble()],
  );
}

// stones sitting on ground the opponent owns
Set<Point<int>> deadStones(
  Board board,
  List<double> ownership, {
  double threshold = 0.6,
}) {
  final out = <Point<int>>{};
  for (final e in board.stones.entries) {
    final o = ownership[e.key.y * board.width + e.key.x];
    final enemyOwned = e.value == Stone.black ? o < -threshold : o > threshold;
    if (enemyOwned) out.add(e.key);
  }
  return out;
}

// the recommendation from one timed 200-visit query: a fast phone can
// afford deep, a slow one drops to fast
String depthForMs(int ms) {
  if (ms > 4000) return 'fast';
  if (ms < 1200) return 'deep';
  return 'normal';
}

abstract class KatagoTransport {
  Future<void> start();
  void send(String line);
  Stream<String> get lines;
  void kill();
}

// one query in flight: a newer position terminates the previous query and
// its late reply is dropped by id
class KatagoClient {
  final KatagoTransport transport;
  StreamSubscription<String>? _sub;
  int _counter = 0;
  String? _activeId;
  Completer<AnalysisResult?>? _pending;
  int? _height;
  Future<void>? _starting;

  KatagoClient(this.transport);

  // one start shared by overlapping callers, false when the process
  // refuses to come up
  Future<bool> _ensureStarted() async {
    try {
      await (_starting ??= _doStart());
      return true;
    } catch (_) {
      _starting = null;
      return false;
    }
  }

  Future<void> _doStart() async {
    await transport.start();
    _sub = transport.lines.listen(_onLine, onDone: _onDied, onError: (_) {});
  }

  void _onLine(String line) {
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(line) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    if (json['id'] != _activeId || json.containsKey('action')) return;
    final pending = _pending;
    _pending = null;
    _activeId = null;
    if (json['error'] != null) {
      pending?.complete(null);
      return;
    }
    try {
      pending?.complete(parseResult(json, _height!));
    } catch (_) {
      pending?.complete(null);
    }
  }

  void _onDied() {
    _pending?.complete(null);
    _pending = null;
    _activeId = null;
    _starting = null;
  }

  // null when cancelled by a newer query, on an engine error or death
  Future<AnalysisResult?> analyse({
    required Board board,
    required Stone toPlay,
    required String rules,
    required double komi,
    required int maxVisits,
    bool includeOwnership = true,
    bool includePolicy = false,
    List<Point<int>> avoid = const [],
  }) async {
    if (!await _ensureStarted()) return null;
    if (_activeId != null) {
      transport.send(
        jsonEncode({'action': 'terminate', 'terminateId': _activeId}),
      );
      _pending?.complete(null);
    }
    final id = 'q${_counter++}';
    final completer = Completer<AnalysisResult?>();
    _activeId = id;
    _pending = completer;
    _height = board.height;
    transport.send(
      jsonEncode(
        buildQuery(
          id: id,
          board: board,
          toPlay: toPlay,
          rules: rules,
          komi: komi,
          maxVisits: maxVisits,
          includeOwnership: includeOwnership,
          includePolicy: includePolicy,
          avoid: avoid,
        ),
      ),
    );
    return completer.future;
  }

  void dispose() {
    _pending?.complete(null);
    _pending = null;
    _sub?.cancel();
    transport.kill();
    _starting = null;
  }
}
