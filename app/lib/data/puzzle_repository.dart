import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'models.dart';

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
    final rows = await db.query('collections', orderBy: 'rating DESC');
    return rows.map(PuzzleCollection.fromRow).toList();
  }

  Future<List<PuzzleSummary>> puzzlesOf(int collectionId) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'name', 'rank'],
      where: 'collection_id = ?',
      whereArgs: [collectionId],
      orderBy: 'id',
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }

  Future<Puzzle> puzzle(int id) async {
    final rows = await db.query('puzzles', where: 'id = ?', whereArgs: [id]);
    return Puzzle.fromRow(rows.single);
  }

  Future<List<PuzzleSummary>> candidates(int minRank, int maxRank,
      {int limit = 50}) async {
    final rows = await db.query(
      'puzzles',
      columns: ['id', 'name', 'rank'],
      where: 'rank BETWEEN ? AND ? AND rank >= 1',
      whereArgs: [minRank, maxRank],
      orderBy: 'RANDOM()',
      limit: limit,
    );
    return rows.map(PuzzleSummary.fromRow).toList();
  }
}
