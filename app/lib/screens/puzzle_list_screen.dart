import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../domain/rating.dart';
import 'puzzle_screen.dart';

class PuzzleListScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final PuzzleCollection collection;
  final AttemptMode mode;
  final String? type;

  const PuzzleListScreen(
      {super.key,
      required this.repo,
      required this.user,
      required this.collection,
      this.mode = AttemptMode.browse,
      this.type});

  @override
  State<PuzzleListScreen> createState() => _PuzzleListScreenState();
}

class _PuzzleListScreenState extends State<PuzzleListScreen> {
  String? _title;

  @override
  void initState() {
    super.initState();
    _loadTitle();
  }

  Future<void> _loadTitle() async {
    final lang = await effectivePuzzleLanguage(widget.user);
    final tr =
        await widget.repo.translationsFor(lang, {widget.collection.name});
    if (!mounted) return;
    setState(() => _title = tr[widget.collection.name]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title ?? widget.collection.name)),
      body: FutureBuilder<List<PuzzleSummary>>(
        future: widget.repo.puzzlesOf(widget.collection.id, type: widget.type),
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
                      repo: widget.repo,
                      user: widget.user,
                      playlist: puzzles.map((s) => s.id).toList(),
                      index: i,
                      mode: widget.mode,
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
