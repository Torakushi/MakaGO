import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../engine/move_tree.dart';
import '../goban/board.dart';

class PuzzleCollection {
  final int id;
  final String name;
  final int puzzleCount;
  final double rating;
  final int ratingCount;

  const PuzzleCollection({
    required this.id,
    required this.name,
    required this.puzzleCount,
    required this.rating,
    required this.ratingCount,
  });

  factory PuzzleCollection.fromRow(Map<String, Object?> row) =>
      PuzzleCollection(
        id: row['id'] as int,
        // cleaned like the move texts so the hashes match
        name: MoveNode.cleanText(row['name']) ?? row['name'] as String,
        puzzleCount: row['puzzle_count'] as int,
        rating: (row['rating'] as num).toDouble(),
        ratingCount: row['rating_count'] as int,
      );

  // the prefix marks our own collections, it is not part of the title
  String get title =>
      name.replaceFirst(RegExp(r'^\[MakaGO\]\s*'), '');
}

class PuzzleSummary {
  final int id;
  final int collectionId;
  final String name;
  final int? rank;

  const PuzzleSummary(
      {required this.id,
      required this.collectionId,
      required this.name,
      this.rank});

  factory PuzzleSummary.fromRow(Map<String, Object?> row) => PuzzleSummary(
        id: row['id'] as int,
        collectionId: row['collection_id'] as int,
        name: row['name'] as String,
        rank: row['rank'] as int?,
      );
}

// json text, or a zlib blob in the vendored db
String _treeJson(Object raw) => raw is String
    ? raw
    : utf8.decode(const ZLibDecoder().decodeBytes(raw as Uint8List));

class Puzzle {
  final int id;
  final int collectionId;
  final String name;
  final int? rank;
  final String? description;
  final Board board;
  final MoveNode root;
  final Stone toPlay;

  final bool fixedMoves;
  final bool manualOpponent;

  // what the author called it, the only clue when the text says nothing
  final String? type;

  const Puzzle({
    required this.id,
    required this.collectionId,
    required this.name,
    required this.rank,
    required this.description,
    required this.board,
    required this.root,
    required this.toPlay,
    this.fixedMoves = false,
    this.manualOpponent = false,
    this.type,
  });

  factory Puzzle.fromRow(Map<String, Object?> row) {
    final state =
        jsonDecode(row['initial_state'] as String) as Map<String, dynamic>;
    return Puzzle(
      id: row['id'] as int,
      collectionId: row['collection_id'] as int,
      name: row['name'] as String,
      rank: row['rank'] as int?,
      // cleaned like the move texts so the hashes match
      description: MoveNode.cleanText(row['description']),
      board: Board.fromOgs(
        width: row['width'] as int,
        height: row['height'] as int,
        black: (state['black'] as String?) ?? '',
        white: (state['white'] as String?) ?? '',
      ),
      root: MoveNode.fromJson(
          jsonDecode(_treeJson(row['move_tree']!)) as Map<String, dynamic>),
      toPlay:
          row['initial_player'] == 'white' ? Stone.white : Stone.black,
      fixedMoves: row['player_move_mode'] == 'fixed',
      manualOpponent: row['opponent_move_mode'] == 'manual',
      type: row['puzzle_type'] as String?,
    );
  }
}
