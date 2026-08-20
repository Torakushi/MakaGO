import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../l10n/app_localizations.dart';
import '../data/user_repository.dart';
import '../domain/calibration.dart';
import '../domain/daily.dart';
import '../domain/rating.dart';
import '../domain/theme.dart';
import '../goban/goban_theme.dart';
import '../goban/goban_view.dart';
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
  DailyState? _daily;
  List<Puzzle>? _dailyPuzzles;
  bool _nothingSolved = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    _maybeIntroduceMaka();
  }

  Future<void> _refresh() async {
    final rating = await widget.user.rating();
    final progress = await widget.user.allProgress();
    final solved = progress.values.any(
      (p) => p.status == ProgressStatus.solved,
    );
    if (mounted) {
      setState(() {
        _rating = rating;
        _nothingSolved = !solved;
      });
    }
    if (rating == null) return;
    final store = DailyStore(puzzles: widget.repo, user: widget.user);
    final daily = await store.load(
      DateTime.now(),
      rating: rating,
      calibration: await Calibration.load(widget.user),
    );
    if (daily == null) return;
    final puzzles = [for (final id in daily.ids) await widget.repo.puzzle(id)];
    if (!mounted) return;
    setState(() {
      _daily = daily;
      _dailyPuzzles = puzzles;
    });
  }

  Future<void> _openDaily(int slot) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuickPlayScreen(
          repo: widget.repo,
          user: widget.user,
          dailyIds: _daily!.ids,
          dailyStartSlot: slot,
        ),
      ),
    );
    _refresh();
  }

  Widget _dailyCard(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final daily = _daily!;
    final puzzles = _dailyPuzzles!;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      // the card and the page share a cream in the light theme
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l10n.dailyTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (daily.streak > 1) ...[
                  const SizedBox(width: 8),
                  Text(
                    l10n.dailyStreak(daily.streak),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
            Text(
              l10n.dailyOneTry,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < puzzles.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  _dailySlot(context, i, puzzles[i], daily.states[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dailySlot(
    BuildContext context,
    int slot,
    Puzzle puzzle,
    DailySlotState state,
  ) {
    final pending = state == DailySlotState.pending;
    // the marker grows with the label, someone who needs big text needs it too
    final brightness = Theme.of(context).brightness;
    final iconSize = MediaQuery.textScalerOf(context).scale(14);
    final icon = switch (state) {
      DailySlotState.solved => Icon(
        Icons.check,
        size: iconSize,
        color: solvedColor(brightness),
      ),
      DailySlotState.failed => Icon(
        Icons.close,
        size: iconSize,
        color: failedColor(brightness),
      ),
      DailySlotState.pending => Icon(Icons.chevron_right, size: iconSize),
    };
    // one wood tile per slot, square whatever the zoom region is shaped like
    // landscape is short, the tiles give the room back to the buttons
    final side = MediaQuery.sizeOf(context).height < 500 ? 72.0 : 104.0;
    final tile = Container(
      width: side,
      height: side,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: appGobanTheme.value.wood,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(6),
      child: Opacity(
        opacity: pending ? 1 : 0.45,
        child: Center(
          child: IgnorePointer(
            child: GobanView(
              board: puzzle.board,
              toPlay: puzzle.toPlay,
              zoomed: true,
            ),
          ),
        ),
      ),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: pending ? () => _openDaily(slot) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          tile,
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                puzzle.rank == null ? '?' : rankLabel(puzzle.rank!),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(width: 2),
              icon,
            ],
          ),
        ],
      ),
    );
  }

  // nothing solved yet, point at the tutorials instead of the rated modes
  Widget _learnButton(BuildContext context, AppLocalizations l10n) {
    final button = OutlinedButton.icon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LearnScreen(repo: widget.repo, user: widget.user),
        ),
      ),
      icon: const Icon(Icons.school_outlined),
      label: Text(l10n.learn),
    );
    if (!_nothingSolved) return button;
    return Badge(
      label: Text(l10n.startHere),
      alignment: Alignment.topRight,
      child: button,
    );
  }

  Future<void> _maybeIntroduceMaka() async {
    final show = await widget.user.boolSetting(
      UserRepository.settingShowMascot,
      fallback: true,
    );
    final done = await widget.user.boolSetting(
      UserRepository.kvMakaIntroduced,
      fallback: false,
    );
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
            Text(
              AppLocalizations.of(context)!.makaIntro,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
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
                minHeight: box.maxHeight - 32,
                minWidth: box.maxWidth,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  if (_daily != null && _dailyPuzzles != null) ...[
                    _dailyCard(context),
                    const SizedBox(height: 16),
                  ],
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
                            repo: widget.repo,
                            user: widget.user,
                          ),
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
                          repo: widget.repo,
                          user: widget.user,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.collections_bookmark_outlined),
                    label: Text(l10n.collections),
                  ),
                  const SizedBox(height: 16),
                  _learnButton(context, l10n),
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
