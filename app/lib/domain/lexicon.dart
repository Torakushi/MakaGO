import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../engine/move_tree.dart';
import '../goban/board.dart';

class LexiconDiagram {
  final Board board;
  final List<BoardMark> marks;
  final String caption;

  // 0 = read only, otherwise how many stones the reader may place
  final int tryMoves;
  final Stone first;

  const LexiconDiagram(
    this.board,
    this.marks,
    this.caption, {
    this.tryMoves = 0,
    this.first = Stone.black,
  });
}

class LexiconEntry {
  final String id;
  final List<String> also;
  final String name;
  final String short;
  final String long;
  final LexiconDiagram? diagram;

  const LexiconEntry({
    required this.id,
    required this.also,
    required this.name,
    required this.short,
    required this.long,
    this.diagram,
  });

  // every spelling the notes may use, longest first so "hasamitsuke" beats
  // "hasami". the name often carries a translation in brackets, as in
  // "Shicho (ladder)", and that word is what an english note will use
  List<String> get spellings {
    final lower = name.toLowerCase();
    final all = {id, ...also, lower};
    final bracket = RegExp(r'\(([^)]+)\)').firstMatch(lower);
    if (bracket != null) {
      all.add(bracket.group(1)!);
      all.add(lower.substring(0, bracket.start).trim());
    }
    final out = all.where((w) => w.isNotEmpty).toList();
    out.sort((a, b) => b.length.compareTo(a.length));
    return out;
  }
}

final Map<String, List<LexiconEntry>> _cache = {};

Future<List<LexiconEntry>> loadLexicon(String lang) async {
  final hit = _cache[lang];
  if (hit != null) return hit;
  final raw = await rootBundle.loadString('assets/lexicon.json');
  final doc = jsonDecode(raw) as Map<String, dynamic>;
  final out = <LexiconEntry>[];
  for (final t in (doc['terms'] as List).cast<Map<String, dynamic>>()) {
    String pick(String field) {
      final m = t[field] as Map<String, dynamic>;
      return (m[lang] ?? m['en']) as String;
    }

    out.add(
      LexiconEntry(
        id: t['id'] as String,
        also: ((t['also'] as List?) ?? const []).cast<String>(),
        name: pick('name'),
        short: pick('short'),
        long: pick('long'),
        diagram: t['diagram'] == null
            ? null
            : _diagram(t['diagram'] as Map<String, dynamic>, lang),
      ),
    );
  }
  out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return _cache[lang] = out;
}

// art rows: . empty, X black, O white, lowercase = the same stone under a
// square, 1 a triangle on an empty point, A-C a letter on an empty point
LexiconDiagram _diagram(Map<String, dynamic> d, String lang) {
  final art = (d['art'] as List).cast<String>();
  final stones = <Point<int>, Stone>{};
  final marks = <BoardMark>[];
  for (var y = 0; y < art.length; y++) {
    for (var x = 0; x < art[y].length; x++) {
      final c = art[y][x];
      final p = Point(x, y);
      switch (c) {
        case 'X':
          stones[p] = Stone.black;
        case 'O':
          stones[p] = Stone.white;
        case 'x':
          stones[p] = Stone.black;
          marks.add(BoardMark(p, 'square'));
        case 'o':
          stones[p] = Stone.white;
          marks.add(BoardMark(p, 'square'));
        case '1':
          marks.add(BoardMark(p, 'triangle'));
        case '.':
          break;
        default:
          marks.add(BoardMark(p, c));
      }
    }
  }
  final caption = d['caption'] as Map<String, dynamic>;
  return LexiconDiagram(
    Board(width: art.first.length, height: art.length, stones: stones),
    marks,
    (caption[lang] ?? caption['en']) as String,
    tryMoves: ((d['try'] as num?) ?? 0).toInt(),
    first: d['first'] == 'white' ? Stone.white : Stone.black,
  );
}
