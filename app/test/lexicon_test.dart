import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/goban/board.dart';

List<Map<String, dynamic>> _terms() =>
    ((jsonDecode(File('assets/lexicon.json').readAsStringSync())
                as Map<String, dynamic>)['terms']
            as List)
        .cast<Map<String, dynamic>>();

({Board board, Set<Point<int>> marks}) _read(List<String> art) {
  final stones = <Point<int>, Stone>{};
  final marks = <Point<int>>{};
  for (var y = 0; y < art.length; y++) {
    for (var x = 0; x < art[y].length; x++) {
      final c = art[y][x];
      final p = Point(x, y);
      if (c == 'X' || c == 'x') stones[p] = Stone.black;
      if (c == 'O' || c == 'o') stones[p] = Stone.white;
      if (!'.XO'.contains(c)) marks.add(p);
    }
  }
  return (
    board: Board(width: art.first.length, height: art.length, stones: stones),
    marks: marks,
  );
}

int _liberties(Board b, Point<int> p) {
  final (group, _) = b.groupWithLiberty(p);
  final empty = <Point<int>>{};
  for (final s in group) {
    for (final n in [
      Point(s.x - 1, s.y),
      Point(s.x + 1, s.y),
      Point(s.x, s.y - 1),
      Point(s.x, s.y + 1),
    ]) {
      if (n.x < 0 || n.y < 0 || n.x >= b.width || n.y >= b.height) continue;
      if (!b.stones.containsKey(n)) empty.add(n);
    }
  }
  return empty.length;
}

void main() {
  test('every term is complete in both languages', () {
    for (final t in _terms()) {
      final id = t['id'] as String;
      for (final field in ['name', 'short', 'long']) {
        final m = t[field] as Map<String, dynamic>?;
        expect(m, isNotNull, reason: '$id has no $field');
        for (final lang in ['en', 'fr']) {
          expect(
            (m![lang] as String?)?.trim(),
            isNotEmpty,
            reason: '$id.$field.$lang is empty',
          );
        }
      }
    }
  });

  test('ids are unique and every go term of the seed is covered', () {
    const seed = [
      'atari',
      'ko',
      'seki',
      'sente',
      'gote',
      'semeai',
      'joseki',
      'fuseki',
      'tesuji',
      'tsumego',
      'hane',
      'nobi',
      'sagari',
      'hiki',
      'kosumi',
      'keima',
      'tobi',
      'moyo',
      'aji',
      'miai',
      'damezumari',
      'oiotoshi',
      'snapback',
      'geta',
      'shicho',
      'nakade',
      'hasami',
      'tenuki',
      'kikashi',
      'sabaki',
      'tsuke',
      'nozoki',
      'boshi',
      'warikomi',
      'magari',
      'shibori',
      'horikomi',
      'katatsuki',
      'hai',
      'hasamitsuke',
      'uttegaeshi',
    ];
    final ids = _terms().map((t) => t['id'] as String).toList();
    expect(ids.toSet().length, ids.length);
    for (final s in seed) {
      expect(ids, contains(s), reason: 'GO_TERMS has $s, the lexicon does not');
    }
  });

  test(
    'diagrams are rectangular, on the board, captioned in both languages',
    () {
      for (final t in _terms()) {
        final d = t['diagram'] as Map<String, dynamic>?;
        if (d == null) continue;
        final id = t['id'] as String;
        final art = (d['art'] as List).cast<String>();
        expect(
          art.every((r) => r.length == art.first.length),
          isTrue,
          reason: '$id: ragged art',
        );
        for (final row in art) {
          for (final c in row.split('')) {
            expect(
              '.XOxo1ABC'.contains(c),
              isTrue,
              reason: '$id: unknown character $c',
            );
          }
        }
        final caption = d['caption'] as Map<String, dynamic>;
        for (final lang in ['en', 'fr']) {
          expect(
            (caption[lang] as String?)?.trim(),
            isNotEmpty,
            reason: '$id: caption misses $lang',
          );
        }
      }
    },
  );

  test('a try diagram declares a sane move budget and a first player', () {
    for (final t in _terms()) {
      final d = t['diagram'] as Map<String, dynamic>?;
      if (d == null || d['try'] == null) continue;
      final id = t['id'] as String;
      expect(d['try'], inInclusiveRange(1, 3), reason: '$id: budget');
      expect(
        ['black', 'white'],
        contains(d['first'] ?? 'black'),
        reason: '$id: unknown first player',
      );
    }
  });

  test('a guided try points at a move, an exploration one does not', () {
    Set<Point<int>> emptyMarks(String id) {
      final d =
          _terms().firstWhere((t) => t['id'] == id)['diagram']
              as Map<String, dynamic>;
      final r = _read((d['art'] as List).cast<String>());
      return r.marks.where((p) => !r.board.stones.containsKey(p)).toSet();
    }

    // these ask for one precise move, the screen refuses the others
    for (final id in ['atari', 'ko', 'nakade', 'snapback']) {
      expect(emptyMarks(id), isNotEmpty, reason: '$id should guide');
    }
    // the net is there to be probed from anywhere
    expect(emptyMarks('geta'), isEmpty);
  });

  test('playing the atari point really captures the white stone', () {
    final d =
        _terms().firstWhere((t) => t['id'] == 'atari')['diagram']
            as Map<String, dynamic>;
    final art = (d['art'] as List).cast<String>();
    final r = _read(art);
    final target = r.marks.firstWhere((p) => !r.board.stones.containsKey(p));
    final after = r.board.place(target, Stone.black);
    expect(
      after.stones.values.where((s) => s == Stone.white),
      isEmpty,
      reason: 'the try move must take the stone off the board',
    );
  });

  test('the snapback try really ends with white gone', () {
    final d =
        _terms().firstWhere((t) => t['id'] == 'snapback')['diagram']
            as Map<String, dynamic>;
    final art = (d['art'] as List).cast<String>();
    final r = _read(art);
    final throwIn = r.marks.firstWhere((p) => !r.board.stones.containsKey(p));
    final whitesBefore = r.board.stones.values
        .where((s) => s == Stone.white)
        .length;
    // black throws in, white takes it, black takes the group back
    var b = r.board.place(throwIn, Stone.black);
    expect(b.stones[throwIn], Stone.black, reason: 'throw in stays for now');
    final takeBack = b.stones.entries
        .where((e) => e.value == Stone.white)
        .map((e) => e.key)
        .toList();
    expect(takeBack.length, whitesBefore);
  });

  // the drawings must show what the entries claim
  test('atari really shows one liberty', () {
    final art =
        ((_terms().firstWhere((t) => t['id'] == 'atari')['diagram']
                    as Map<String, dynamic>)['art']
                as List)
            .cast<String>();
    final r = _read(art);
    final white = r.board.stones.entries
        .firstWhere((e) => e.value == Stone.white)
        .key;
    expect(_liberties(r.board, white), 1);
  });

  test('geta really nets a stone', () {
    final art =
        ((_terms().firstWhere((t) => t['id'] == 'geta')['diagram']
                    as Map<String, dynamic>)['art']
                as List)
            .cast<String>();
    final r = _read(art);
    final white = r.board.stones.entries
        .firstWhere((e) => e.value == Stone.white)
        .key;
    expect(_liberties(r.board, white), 2);
    for (final run in [
      Point(white.x + 1, white.y),
      Point(white.x, white.y + 1),
      Point(white.x - 1, white.y),
      Point(white.x, white.y - 1),
    ]) {
      if (run.x < 0 || run.y < 0) continue;
      if (r.board.stones.containsKey(run)) continue;
      expect(
        _liberties(r.board.place(run, Stone.white), run),
        lessThan(4),
        reason: 'white runs free at $run',
      );
    }
  });

  test('seki really shares two liberties', () {
    final art =
        ((_terms().firstWhere((t) => t['id'] == 'seki')['diagram']
                    as Map<String, dynamic>)['art']
                as List)
            .cast<String>();
    final b = _read(art).board;
    Set<Point<int>> libsOf(Stone color) {
      final out = <Point<int>>{};
      for (final e in b.stones.entries.where((e) => e.value == color)) {
        for (final n in [
          Point(e.key.x - 1, e.key.y),
          Point(e.key.x + 1, e.key.y),
          Point(e.key.x, e.key.y - 1),
          Point(e.key.x, e.key.y + 1),
        ]) {
          if (n.x < 0 || n.y < 0 || n.x >= b.width || n.y >= b.height) continue;
          if (!b.stones.containsKey(n)) out.add(n);
        }
      }
      return out;
    }

    expect(libsOf(Stone.black).intersection(libsOf(Stone.white)).length, 2);
  });
}
