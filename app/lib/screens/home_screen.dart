import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../l10n/app_localizations.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import 'collections_screen.dart';
import 'free_board_screen.dart';
import 'learn_screen.dart';
import 'lexicon_screen.dart';
import 'quick_play_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import '../widgets/mascot.dart';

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
    _maybeIntroduceMaka();
  }

  Future<void> _refresh() async {
    final rating = await widget.user.rating();
    if (mounted) setState(() => _rating = rating);
  }

  Future<void> _maybeIntroduceMaka() async {
    final show = await widget.user
        .boolSetting(UserRepository.settingShowMascot, fallback: true);
    final done = await widget.user
        .boolSetting(UserRepository.kvMakaIntroduced, fallback: false);
    if (!show || done || !mounted) return;
    await widget.user.setBoolSetting(UserRepository.kvMakaIntroduced, true);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MascotAvatar(face: MascotFace.neutral, size: 140),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(context)!.makaIntro,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context)!.makaIntroBody,
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.letsGo),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('MakaGO'),
        actions: [
          IconButton(
            tooltip: l10n.stats,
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
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      SettingsScreen(user: widget.user, repo: widget.repo),
                ),
              );
              _refresh();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: box.maxHeight - 32, minWidth: box.maxWidth),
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
                label: Text(l10n.quickPlay),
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
                label: Text(l10n.collections),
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
                label: Text(l10n.learn),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LexiconScreen()),
                ),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(l10n.lexicon),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FreeBoardScreen(user: widget.user),
                  ),
                ),
                icon: const Icon(Icons.grid_on),
                label: Text(l10n.freeBoard),
              ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
