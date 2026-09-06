import 'dart:convert';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../engine/move_tree.dart';
import 'models.dart';

const int tutorialCollectionsStart = 900000001;

// same as norm::hash in ogs-seed, sha256 of the cleaned text in lower hex
String textHash(String cleaned) =>
    sha256.convert(utf8.encode(cleaned)).toString();

class PuzzleRepository {
  final Database db;
  Set<String>? _translationLanguages;
  // lang -> attached language pack db, see data/language_packs.dart
  final Map<String, Database> _packs = {};

  PuzzleRepository(this.db);

  Set<String> get packLanguages => _packs.keys.toSet();

  void addPack(String lang, Database packDb) {
    _packs[lang] = packDb;
    _translationLanguages = null;
  }

  Future<void> removePack(String lang) async {
    await _packs.remove(lang)?.close();
    _translationLanguages = null;
  }

  static Future<PuzzleRepository> openFromAsset() async {
    final factory = databaseFactory;
    final path = p.join(await factory.getDatabasesPath(), 'puzzles.db');
    final bytes = await rootBundle.load('assets/puzzles.db.gz');
    final raw = GZipDecoder().decodeBytes(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
    await factory.writeDatabaseBytes(path, Uint8List.fromList(raw));
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: true),
    );
    return PuzzleRepository(db);
  }

  Future<List<PuzzleCollection>> collections() async {
    final rows = await db.query(
      'collections',
      where: 'id < ?',
      whereArgs: [tutorialCollectionsStart],
      orderBy: 'rating DESC',
    );
    return rows.map(PuzzleCollection.fromRow).toList();
  }

  Future<String?> collectionName(int id) async {
    final rows = await db.query(
      'collections',
      columns: ['name'],
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    final raw = rows.single['name'] as String;
    // cleaned like the move texts so the translation hashes match
    return MoveNode.cleanText(raw) ?? raw;
  }

  // easiest first: the id only says when a collection was written
  Future<List<PuzzleCollection>> tutorialCollections() async {
    final rows = await db.rawQuery(
      'SELECT c.* FROM collections c WHERE c.id >= ? '
      'ORDER BY (SELECT AVG(rank) FROM puzzles p WHERE p.collection_id = c.id),'
      ' c.id',
      [tutorialCollectionsStart],
    );
    return rows.map(PuzzleCollection.fromRow).toList();
  }

  Future<List<PuzzleSummary>> puzzlesOf(
    int collectionId, {
    String? type,
  }) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'collection_id', 'name', 'rank'],
      where: 'collection_id = ?${type == null ? '' : ' AND puzzle_type = ?'}',
      whereArgs: [collectionId, ?type],
      orderBy: 'id',
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }

  // a handful of rows, cheap to list whole
  Future<Set<int>> tutorialPuzzleIds() async {
    final rows = await db.query(
      'puzzles',
      columns: ['id'],
      where: 'collection_id >= ?',
      whereArgs: [tutorialCollectionsStart],
    );
    return {for (final r in rows) r['id'] as int};
  }

  // the ogs puzzle types actually present, most common first
  Future<List<String>> puzzleTypes() async {
    final rows = await db.rawQuery(
      'SELECT puzzle_type AS t, COUNT(*) AS n FROM puzzles '
      'WHERE puzzle_type IS NOT NULL GROUP BY t ORDER BY n DESC',
    );
    return [for (final r in rows) r['t'] as String];
  }

  Future<Set<int>> collectionsWithType(String type) async {
    final rows = await db.rawQuery(
      'SELECT DISTINCT collection_id FROM puzzles WHERE puzzle_type = ?',
      [type],
    );
    return {for (final r in rows) r['collection_id'] as int};
  }

  Future<Map<int, double>> collectionAvgRanks() async {
    final rows = await db.rawQuery(
      'SELECT collection_id, AVG(rank) AS avg_rank FROM puzzles '
      'WHERE rank IS NOT NULL GROUP BY collection_id',
    );
    return {
      for (final r in rows)
        if (r['avg_rank'] != null)
          r['collection_id'] as int: (r['avg_rank'] as num).toDouble(),
    };
  }

  Future<Map<int, int>> solvedCounts(Set<int> solvedIds) async {
    final counts = <int, int>{};
    final ids = solvedIds.toList();
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, min(i + 500, ids.length));
      final marks = List.filled(chunk.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT collection_id, COUNT(*) AS n FROM puzzles '
        'WHERE id IN ($marks) GROUP BY collection_id',
        chunk,
      );
      for (final r in rows) {
        final id = r['collection_id'] as int;
        counts[id] = (counts[id] ?? 0) + (r['n'] as int);
      }
    }
    return counts;
  }

  Future<Map<int, int>> ranksOf(Set<int> puzzleIds) async {
    final ranks = <int, int>{};
    final ids = puzzleIds.toList();
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, min(i + 500, ids.length));
      final marks = List.filled(chunk.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT id, rank FROM puzzles WHERE id IN ($marks) '
        'AND rank IS NOT NULL',
        chunk,
      );
      for (final r in rows) {
        ranks[r['id'] as int] = r['rank'] as int;
      }
    }
    return ranks;
  }

  Future<Puzzle> puzzle(int id) async {
    final rows = await db.query('puzzles', where: 'id = ?', whereArgs: [id]);
    return Puzzle.fromRow(rows.single);
  }

  // no table means english everywhere
  Future<Set<String>> translationLanguages() async {
    if (_translationLanguages != null) return _translationLanguages!;
    final langs = <String>{..._packs.keys};
    final table = await db.query(
      'sqlite_master',
      columns: ['name'],
      where: "type = 'table' AND name = 'translations'",
    );
    if (table.isNotEmpty) {
      final rows = await db.rawQuery('SELECT DISTINCT lang FROM translations');
      langs.addAll(rows.map((r) => r['lang'] as String));
    }
    return _translationLanguages = langs;
  }

  // cleaned text -> translation, a miss falls back to english
  Future<Map<String, String>> translationsFor(
    String lang,
    Set<String> texts,
  ) async {
    if (texts.isEmpty) return const {};
    if (!(await translationLanguages()).contains(lang)) return const {};
    final source = _packs[lang] ?? db;
    final byHash = {for (final t in texts) textHash(t): t};
    final hashes = byHash.keys.toList();
    final out = <String, String>{};
    for (var i = 0; i < hashes.length; i += 500) {
      final chunk = hashes.sublist(i, min(i + 500, hashes.length));
      final marks = List.filled(chunk.length, '?').join(',');
      final rows = await source.rawQuery(
        'SELECT hash, translation FROM translations '
        'WHERE lang = ? AND hash IN ($marks)',
        [lang, ...chunk],
      );
      for (final r in rows) {
        out[byHash[r['hash'] as String]!] = r['translation'] as String;
      }
    }
    return out;
  }

  // marks on the initial position mean a lesson, kept out of ranked. Same for
  // a tree with no winning line
  Future<List<PuzzleSummary>> candidates(
    int minRank,
    int maxRank, {
    int limit = 150,
  }) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'collection_id', 'name', 'rank'],
      where:
          'rank BETWEEN ? AND ? AND rank >= 1 AND collection_id < ? '
          'AND root_marks = 0 AND solvable = 1 '
          "AND (player_move_mode IS NULL OR player_move_mode != 'fixed')",
      whereArgs: [minRank, maxRank, tutorialCollectionsStart],
      orderBy: 'RANDOM()',
      limit: limit,
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }
}
