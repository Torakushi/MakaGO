import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../l10n/app_localizations.dart';
import '../navigation.dart';
import 'puzzle_list_screen.dart';

class LearnScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const LearnScreen({super.key, required this.repo, required this.user});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _TutorialEntry {
  final PuzzleCollection collection;
  final int solved;
  final int total;

  const _TutorialEntry(this.collection, this.solved, this.total);
}

class _LearnScreenState extends State<LearnScreen> with RouteAware {
  List<_TutorialEntry>? _entries;
  Map<String, String> _names = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() {
    _load();
  }

  Future<void> _load() async {
    final collections = await widget.repo.tutorialCollections();
    final progress = await widget.user.allProgress();
    final entries = <_TutorialEntry>[];
    for (final c in collections) {
      final puzzles = await widget.repo.puzzlesOf(c.id);
      final solved = puzzles
          .where((p) => progress[p.id]?.status == ProgressStatus.solved)
          .length;
      entries.add(_TutorialEntry(c, solved, puzzles.length));
    }
    final lang = await effectivePuzzleLanguage(widget.user);
    final names = await widget.repo.translationsFor(lang, {
      for (final e in entries) e.collection.title,
    });
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _names = names;
    });
  }

  String _title(PuzzleCollection c) => _names[c.title] ?? c.title;

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.learn)),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, i) {
                final entry = entries[i];
                final done = entry.total > 0 && entry.solved == entry.total;
                return ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text(
                    _title(entry.collection),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    AppLocalizations.of(
                      context,
                    )!.solvedCount(entry.solved, entry.total),
                  ),
                  trailing: done
                      ? Icon(
                          Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PuzzleListScreen(
                          repo: widget.repo,
                          user: widget.user,
                          collection: entry.collection,
                          mode: AttemptMode.learn,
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
