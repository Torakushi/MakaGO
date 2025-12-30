import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import 'puzzle_screen.dart';

class PuzzleListScreen extends StatelessWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final PuzzleCollection collection;
  final AttemptMode mode;

  const PuzzleListScreen(
      {super.key,
      required this.repo,
      required this.user,
      required this.collection,
      this.mode = AttemptMode.browse});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(collection.name)),
      body: FutureBuilder<List<PuzzleSummary>>(
        future: repo.puzzlesOf(collection.id),
        builder: (context, snapshot) {
          final puzzles = snapshot.data;
          if (puzzles == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.builder(
            itemCount: puzzles.length,
            itemBuilder: (context, i) {
              final p = puzzles[i];
              return ListTile(
                title: Text(p.name),
                trailing: p.rank == null ? null : Text(rankLabel(p.rank!)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PuzzleScreen(
                      repo: repo,
                      user: user,
                      playlist: puzzles.map((s) => s.id).toList(),
                      index: i,
                      mode: mode,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
