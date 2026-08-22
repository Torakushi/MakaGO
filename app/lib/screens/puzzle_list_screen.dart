import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../domain/rating.dart';
import '../domain/theme.dart';
import '../l10n/app_localizations.dart';
import '../navigation.dart';
import 'puzzle_screen.dart';

class PuzzleListScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final PuzzleCollection collection;
  final AttemptMode mode;
  final String? type;

  const PuzzleListScreen({
    super.key,
    required this.repo,
    required this.user,
    required this.collection,
    this.mode = AttemptMode.browse,
    this.type,
  });

  @override
  State<PuzzleListScreen> createState() => _PuzzleListScreenState();
}

class _PuzzleListScreenState extends State<PuzzleListScreen> with RouteAware {
  String? _title;
  Map<String, String> _names = const {};
  List<PuzzleSummary>? _puzzles;
  Map<int, ProgressStatus> _status = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final puzzles = await widget.repo.puzzlesOf(
      widget.collection.id,
      type: widget.type,
    );
    final lang = await effectivePuzzleLanguage(widget.user);
    final tr = await widget.repo.translationsFor(lang, {
      widget.collection.title,
      for (final p in puzzles) p.name,
    });
    final progress = await widget.user.allProgress();
    if (!mounted) return;
    setState(() {
      _puzzles = puzzles;
      _title = tr[widget.collection.title];
      _names = tr;
      _status = {for (final e in progress.entries) e.key: e.value.status};
    });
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

  // fires on the way back from a puzzle, even after next replaced the route
  @override
  void didPopNext() {
    _reloadProgress();
  }

  // one query, cheap enough to run on every return from a puzzle
  Future<void> _reloadProgress() async {
    final progress = await widget.user.allProgress();
    if (!mounted) return;
    setState(() {
      _status = {for (final e in progress.entries) e.key: e.value.status};
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(_title ?? widget.collection.title)),
      body: Builder(
        builder: (context) {
          final puzzles = _puzzles;
          if (puzzles == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final solved = puzzles
              .where((p) => _status[p.id] == ProgressStatus.solved)
              .length;
          // every tutorial puzzle is 30k, the label would say nothing
          final tutorial = widget.collection.id >= tutorialCollectionsStart;
          return Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    l10n.solvedCount(solved, puzzles.length),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: puzzles.length,
                  itemBuilder: (context, i) {
                    final p = puzzles[i];
                    final done = _status[p.id] == ProgressStatus.solved;
                    return ListTile(
                      // the width stays reserved, else the titles drift
                      leading: SizedBox(
                        width: 24,
                        child: done
                            ? Icon(
                                Icons.check_circle,
                                color: solvedColor(
                                  Theme.of(context).brightness,
                                ),
                                semanticLabel: l10n.solvedCaption,
                              )
                            : null,
                      ),
                      title: Text(_names[p.name] ?? p.name),
                      trailing: p.rank == null || tutorial
                          ? null
                          : Text(rankLabel(p.rank!)),
                      onTap: () {
                        Navigator.push(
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
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
