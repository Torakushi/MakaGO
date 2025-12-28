import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import 'puzzle_list_screen.dart';

enum _Sort { rating, level, progress }

class CollectionsScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const CollectionsScreen({super.key, required this.repo, required this.user});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  List<PuzzleCollection>? _collections;
  Map<int, double> _avgRanks = {};
  Map<int, int> _solved = {};
  _Sort _sort = _Sort.rating;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final collections = await widget.repo.collections();
    final avgRanks = await widget.repo.collectionAvgRanks();
    final progress = await widget.user.allProgress();
    final solvedIds = progress.values
        .where((p) => p.status == ProgressStatus.solved)
        .map((p) => p.puzzleId)
        .toSet();
    final solved = await widget.repo.solvedCounts(solvedIds);
    if (!mounted) return;
    setState(() {
      _collections = collections;
      _avgRanks = avgRanks;
      _solved = solved;
    });
  }

  List<PuzzleCollection> _visible() {
    final needle = _search.trim().toLowerCase();
    final list = _collections!
        .where((c) => needle.isEmpty || c.name.toLowerCase().contains(needle))
        .toList();
    switch (_sort) {
      case _Sort.rating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case _Sort.level:
        list.sort((a, b) => (_avgRanks[a.id] ?? 99).compareTo(
            _avgRanks[b.id] ?? 99));
      case _Sort.progress:
        double fraction(PuzzleCollection c) =>
            c.puzzleCount == 0 ? 0 : (_solved[c.id] ?? 0) / c.puzzleCount;
        list.sort((a, b) => fraction(b).compareTo(fraction(a)));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final collections = _collections;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Collections'),
        actions: [
          PopupMenuButton<_Sort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.rating, child: Text('Best rated')),
              PopupMenuItem(value: _Sort.level, child: Text('Easiest first')),
              PopupMenuItem(
                  value: _Sort.progress, child: Text('Most solved')),
            ],
          ),
        ],
      ),
      body: collections == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search collections',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                Expanded(
                  child: Builder(builder: (context) {
                    final visible = _visible();
                    return ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, i) {
                        final c = visible[i];
                        final avg = _avgRanks[c.id];
                        final solved = _solved[c.id] ?? 0;
                        final parts = [
                          '${c.puzzleCount} puzzles',
                          '★ ${c.rating.toStringAsFixed(1)}',
                          if (avg != null) '~${rankLabel(avg.round())}',
                          if (solved > 0) '$solved/${c.puzzleCount} solved',
                        ];
                        return ListTile(
                          title: Text(c.name,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(parts.join(' • ')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PuzzleListScreen(
                                    repo: widget.repo,
                                    user: widget.user,
                                    collection: c),
                              ),
                            );
                            _load();
                          },
                        );
                      },
                    );
                  }),
                ),
              ],
            ),
    );
  }
}
