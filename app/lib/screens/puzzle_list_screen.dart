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
  Map<String, String> _names = const {};
  List<PuzzleSummary>? _puzzles;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final puzzles =
        await widget.repo.puzzlesOf(widget.collection.id, type: widget.type);
    final lang = await effectivePuzzleLanguage(widget.user);
    final tr = await widget.repo.translationsFor(lang, {
      widget.collection.title,
      for (final p in puzzles) p.name,
    });
    if (!mounted) return;
    setState(() {
      _puzzles = puzzles;
      _title = tr[widget.collection.title];
      _names = tr;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_title ?? widget.collection.title)),
      body: Builder(
        builder: (context) {
          final puzzles = _puzzles;
          if (puzzles == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView.builder(
            itemCount: puzzles.length,
            itemBuilder: (context, i) {
              final p = puzzles[i];
              return ListTile(
                title: Text(_names[p.name] ?? p.name),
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
