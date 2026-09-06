import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/engine/katago_client.dart';
import 'package:makago/goban/board.dart';

class FakeTransport implements KatagoTransport {
  final controller = StreamController<String>.broadcast();
  final sent = <String>[];
  int starts = 0;

  @override
  Future<void> start() async {
    starts++;
  }

  @override
  Stream<String> get lines => controller.stream;

  @override
  void send(String line) => sent.add(line);

  @override
  void kill() {}

  Map<String, dynamic> lastQuery() =>
      jsonDecode(sent.last) as Map<String, dynamic>;

  void reply(Map<String, Object> json) => controller.add(jsonEncode(json));
}

Map<String, Object> replyFor(String id, {int size = 19}) => {
  'id': id,
  'isDuringSearch': false,
  'rootInfo': {'winrate': 0.62, 'scoreLead': 3.2, 'visits': 203},
  'moveInfos': [
    {'move': 'D4', 'winrate': 0.60, 'scoreLead': 2.9, 'order': 1},
    {'move': 'C3', 'winrate': 0.62, 'scoreLead': 3.2, 'order': 0},
    {'move': 'pass', 'winrate': 0.50, 'scoreLead': 0.0, 'order': 2},
    {'move': 'Q16', 'winrate': 0.55, 'scoreLead': 1.0, 'order': 3},
    {'move': 'R4', 'winrate': 0.54, 'scoreLead': 0.9, 'order': 4},
  ],
  'ownership': List.filled(size * size, 0.0),
};

class _ThrowingTransport implements KatagoTransport {
  @override
  Future<void> start() async => throw Exception('no exec');

  @override
  Stream<String> get lines => const Stream.empty();

  @override
  void send(String line) {}

  @override
  void kill() {}
}

void main() {
  group('gtp coordinates', () {
    test('skip the letter I and count rows from the bottom', () {
      expect(gtpVertex(const Point(0, 0), 19), 'A19');
      expect(gtpVertex(const Point(8, 0), 19), 'J19');
      expect(gtpVertex(const Point(18, 18), 19), 'T1');
      expect(gtpVertex(const Point(3, 15), 19), 'D4');
      expect(gtpVertex(const Point(0, 8), 9), 'A1');
    });

    test('parse back every vertex of a 19x19', () {
      for (var x = 0; x < 19; x++) {
        for (var y = 0; y < 19; y++) {
          final p = Point(x, y);
          expect(parseGtpVertex(gtpVertex(p, 19), 19), p);
        }
      }
      expect(parseGtpVertex('pass', 19), isNull);
    });
  });

  test('the query carries the position as initial stones', () {
    final board = Board(
      width: 9,
      height: 9,
      stones: {const Point(2, 2): Stone.black, const Point(6, 6): Stone.white},
    );
    final q = buildQuery(
      id: 'q1',
      board: board,
      toPlay: Stone.white,
      rules: 'japanese',
      komi: 6.5,
      maxVisits: 200,
    );
    expect(q['initialStones'], [
      ['B', 'C7'],
      ['W', 'G3'],
    ]);
    expect(q['initialPlayer'], 'W');
    expect(q['rules'], 'japanese');
    expect(q['komi'], 6.5);
    expect(q['boardXSize'], 9);
    expect(q['boardYSize'], 9);
    expect(q['includeOwnership'], isTrue);
    expect(q['maxVisits'], 200);
  });

  test('an avoid list fences both players until deep in the search', () {
    final board = Board(
      width: 9,
      height: 9,
      stones: {const Point(0, 0): Stone.black},
    );
    final q = buildQuery(
      id: 'q1',
      board: board,
      toPlay: Stone.black,
      rules: 'chinese',
      komi: 7.5,
      maxVisits: 200,
      avoid: const [Point(8, 8), Point(7, 8)],
    );
    final avoid = q['avoidMoves'] as List;
    expect(avoid, hasLength(2));
    final black = avoid.first as Map;
    expect(black['player'], 'B');
    expect(black['moves'], ['J1', 'H1']);
    expect(black['untilDepth'], 50);
    expect((avoid.last as Map)['player'], 'W');

    expect(
      buildQuery(
        id: 'q2',
        board: board,
        toPlay: Stone.black,
        rules: 'chinese',
        komi: 7.5,
        maxVisits: 200,
      ).containsKey('avoidMoves'),
      isFalse,
    );
  });

  test('the reply parser sorts by order, skips pass and keeps three', () {
    final r = parseResult(
      jsonDecode(jsonEncode(replyFor('q1'))) as Map<String, dynamic>,
      19,
    );
    expect(r.winrate, 0.62);
    expect(r.scoreLead, 3.2);
    expect(r.bestMoves, hasLength(3));
    expect(r.bestMoves.first.point, const Point(2, 16));
    expect(r.bestMoves[1].point, const Point(3, 15));
    expect(r.bestMoves[2].point, const Point(15, 3));
    expect(r.ownership, hasLength(361));
  });

  test('a stone on ground the opponent owns is dead', () {
    final board = Board(
      width: 3,
      height: 3,
      stones: {const Point(0, 0): Stone.white, const Point(2, 2): Stone.black},
    );
    // black owns everything: the white stone is dead, the black one lives
    final ownership = List.filled(9, 1.0);
    expect(deadStones(board, ownership), {const Point(0, 0)});
    // below the threshold nothing is called
    expect(deadStones(board, List.filled(9, 0.5)), isEmpty);
  });

  test('the depth recommendation follows the measured time', () {
    expect(depthForMs(5000), 'fast');
    expect(depthForMs(4001), 'fast');
    expect(depthForMs(4000), 'normal');
    expect(depthForMs(1200), 'normal');
    expect(depthForMs(1199), 'deep');
  });

  group('client', () {
    late FakeTransport transport;
    late KatagoClient client;
    final board = Board(width: 19, height: 19, stones: const {});

    Future<AnalysisResult?> analyse() => client.analyse(
      board: board,
      toPlay: Stone.black,
      rules: 'chinese',
      komi: 7.5,
      maxVisits: 200,
    );

    setUp(() {
      transport = FakeTransport();
      client = KatagoClient(transport);
    });

    tearDown(() => client.dispose());

    test('a reply resolves the matching query', () async {
      final future = analyse();
      await Future<void>.delayed(Duration.zero);
      transport.reply(replyFor(transport.lastQuery()['id'] as String));
      final r = await future;
      expect(r, isNotNull);
      expect(r!.winrate, 0.62);
    });

    test('a newer position terminates the previous query', () async {
      final first = analyse();
      await Future<void>.delayed(Duration.zero);
      final firstId = transport.lastQuery()['id'] as String;
      final second = analyse();
      await Future<void>.delayed(Duration.zero);

      expect(await first, isNull);
      final terminate = jsonDecode(transport.sent[1]) as Map<String, dynamic>;
      expect(terminate['action'], 'terminate');
      expect(terminate['terminateId'], firstId);

      transport.reply(replyFor(transport.lastQuery()['id'] as String));
      expect(await second, isNotNull);
    });

    test('a stale reply and a terminate echo are dropped', () async {
      final future = analyse();
      await Future<void>.delayed(Duration.zero);
      final id = transport.lastQuery()['id'] as String;
      transport.reply({'id': 'ghost', 'rootInfo': {}});
      transport.reply({'action': 'terminate', 'terminateId': 'ghost'});
      transport.reply(replyFor(id));
      expect(await future, isNotNull);
    });

    test('overlapping first queries start the transport once', () async {
      final first = analyse();
      final second = analyse();
      await Future<void>.delayed(Duration.zero);
      expect(transport.starts, 1);
      expect(await first, isNull);
      transport.reply(replyFor(transport.lastQuery()['id'] as String));
      expect(await second, isNotNull);
    });

    test('a transport that cannot start resolves null', () async {
      final broken = KatagoClient(_ThrowingTransport());
      final r = await broken.analyse(
        board: board,
        toPlay: Stone.black,
        rules: 'chinese',
        komi: 7.5,
        maxVisits: 200,
      );
      expect(r, isNull);
    });

    test('an engine error and a dead engine both resolve null', () async {
      final future = analyse();
      await Future<void>.delayed(Duration.zero);
      transport.reply({
        'id': transport.lastQuery()['id'] as String,
        'error': 'boom',
      });
      expect(await future, isNull);

      final next = analyse();
      await Future<void>.delayed(Duration.zero);
      await transport.controller.close();
      expect(await next, isNull);
    });
  });
}
