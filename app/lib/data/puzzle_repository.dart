import 'dart:math';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'models.dart';

const int tutorialCollectionsStart = 900000001;

class PuzzleRepository {
  final Database db;

  PuzzleRepository(this.db);

  static Future<PuzzleRepository> openFromAsset() async {
    final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
    final path = kIsWeb
        ? 'puzzles.db'
        : p.join(await factory.getDatabasesPath(), 'puzzles.db');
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

  Future<List<PuzzleCollection>> tutorialCollections() async {
    final rows = await db.query(
      'collections',
      where: 'id >= ?',
      whereArgs: [tutorialCollectionsStart],
      orderBy: 'id',
    );
    return rows.map(PuzzleCollection.fromRow).toList();
  }

  Future<List<PuzzleSummary>> puzzlesOf(int collectionId) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'collection_id', 'name', 'rank'],
      where: 'collection_id = ?',
      whereArgs: [collectionId],
      orderBy: 'id',
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }

  Future<Map<int, double>> collectionAvgRanks() async {
    final rows = await db.rawQuery(
      'SELECT collection_id, AVG(rank) AS avg_rank FROM puzzles '
      'WHERE rank IS NOT NULL GROUP BY collection_id',
    );
    return {
      for (final r in rows)
        if (r['avg_rank'] != null)
          r['collection_id'] as int: (r['avg_rank'] as num).toDouble()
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

  Future<List<PuzzleSummary>> candidates(int minRank, int maxRank,
      {int limit = 150}) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'collection_id', 'name', 'rank'],
      where: 'rank BETWEEN ? AND ? AND (rank >= 1 OR collection_id >= ?)',
      whereArgs: [minRank, maxRank, tutorialCollectionsStart],
      orderBy: 'RANDOM()',
      limit: limit,
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }
}
