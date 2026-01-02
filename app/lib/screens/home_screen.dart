import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import 'collections_screen.dart';
import 'learn_screen.dart';
import 'quick_play_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const HomeScreen({super.key, required this.repo, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  double? _rating;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final rating = await widget.user.rating();
    if (mounted) setState(() => _rating = rating);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MakaGO'),
        actions: [
          IconButton(
            tooltip: 'Stats',
            icon: const Icon(Icons.show_chart),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    StatsScreen(repo: widget.repo, user: widget.user),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(user: widget.user),
                ),
              );
              _refresh();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_rating != null) ...[
                Text(
                  ratingLabel(_rating!),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 24),
              ],
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => QuickPlayScreen(
                          repo: widget.repo, user: widget.user),
                    ),
                  );
                  _refresh();
                },
                icon: const Icon(Icons.play_arrow),
                label: const Text('Quick Play'),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CollectionsScreen(
                        repo: widget.repo, user: widget.user),
                  ),
                ),
                icon: const Icon(Icons.collections_bookmark_outlined),
                label: const Text('Collections'),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        LearnScreen(repo: widget.repo, user: widget.user),
                  ),
                ),
                icon: const Icon(Icons.school_outlined),
                label: const Text('Learn'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
