import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import 'puzzle_list_screen.dart';

class CollectionsScreen extends StatelessWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const CollectionsScreen({super.key, required this.repo, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Collections')),
      body: FutureBuilder<List<PuzzleCollection>>(
        future: repo.collections(),
        builder: (context, snapshot) {
          final collections = snapshot.data;
          if (collections == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.builder(
            itemCount: collections.length,
            itemBuilder: (context, i) {
              final c = collections[i];
              return ListTile(
                title: Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                    '${c.puzzleCount} puzzles • ★ ${c.rating.toStringAsFixed(1)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        PuzzleListScreen(repo: repo, user: user, collection: c),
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
