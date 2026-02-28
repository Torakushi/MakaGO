import 'dart:convert';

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

class Puzzle {
  final int id;
  final int collectionId;
  final String name;
  final int? rank;
  final String? description;
  final Board board;
  final MoveNode root;
  final Stone toPlay;

  const Puzzle({
    required this.id,
    required this.collectionId,
    required this.name,
    required this.rank,
    required this.description,
    required this.board,
    required this.root,
    required this.toPlay,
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
          jsonDecode(row['move_tree'] as String) as Map<String, dynamic>),
      toPlay:
          row['initial_player'] == 'white' ? Stone.white : Stone.black,
    );
  }
}
