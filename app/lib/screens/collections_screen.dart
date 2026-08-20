import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../domain/puzzle_type.dart';
import '../domain/rating.dart';
import '../l10n/app_localizations.dart';
import 'puzzle_list_screen.dart';

enum _Sort { rating, popular, level, progress }

class CollectionsScreen extends StatefulWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const CollectionsScreen({super.key, required this.repo, required this.user});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  List<PuzzleCollection>? _collections;
  Map<String, String> _names = const {};
  Map<int, double> _avgRanks = {};
  Map<int, int> _solved = {};
  final FocusNode _searchFocus = FocusNode();
  Set<int> _favorites = {};
  double? _rating;
  _Sort _sort = _Sort.rating;
  String _search = '';
  bool _favoritesOnly = false;
  RangeValues _rankRange = const RangeValues(0, 38);
  RangeValues _ratingRange = const RangeValues(3, 5);
  List<String> _types = const [];
  String? _type;
  Set<int> _withType = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final collections = await widget.repo.collections();
    final avgRanks = await widget.repo.collectionAvgRanks();
    final progress = await widget.user.allProgress();
    final favorites = await widget.user.favoriteCollections();
    final solvedIds = progress.values
        .where((p) => p.status == ProgressStatus.solved)
        .map((p) => p.puzzleId)
        .toSet();
    final solved = await widget.repo.solvedCounts(solvedIds);
    final rating = await widget.user.rating();
    final types = await widget.repo.puzzleTypes();
    final lang = await effectivePuzzleLanguage(widget.user);
    final names = await widget.repo.translationsFor(lang, {
      for (final c in collections) c.name,
    });
    if (!mounted) return;
    setState(() {
      _collections = collections;
      _types = types;
      _names = names;
      _avgRanks = avgRanks;
      _solved = solved;
      _favorites = favorites;
      _rating = rating;
    });
  }

  List<PuzzleCollection> _recommended() {
    final rating = _rating;
    if (rating == null) return const [];
    final candidates =
        _collections!.where((c) {
          if (_type != null && !_withType.contains(c.id)) return false;
          final avg = _avgRanks[c.id];
          return avg != null &&
              (avg - rating).abs() <= 4 &&
              c.rating >= 4.0 &&
              c.ratingCount >= 50;
        }).toList()..sort(
          (a, b) => (b.rating * log(b.ratingCount + 1)).compareTo(
            a.rating * log(a.ratingCount + 1),
          ),
        );
    return candidates.take(5).toList();
  }

  bool _unsolvedOnly = false;

  bool get _filtersActive =>
      _rankRange != const RangeValues(0, 38) ||
      _ratingRange != const RangeValues(3, 5) ||
      _unsolvedOnly ||
      _type != null;

  Future<void> _setType(String? type) async {
    final ids = type == null
        ? const <int>{}
        : await widget.repo.collectionsWithType(type);
    if (!mounted) return;
    setState(() {
      _type = type;
      _withType = ids;
    });
  }

  String _name(PuzzleCollection c) => _names[c.name] ?? c.name;

  List<PuzzleCollection> _visible() {
    final needle = _search.trim().toLowerCase();
    final list = _collections!.where((c) {
      // search matches the shown name and the original one
      if (needle.isNotEmpty &&
          !_name(c).toLowerCase().contains(needle) &&
          !c.name.toLowerCase().contains(needle)) {
        return false;
      }
      if (_favoritesOnly && !_favorites.contains(c.id)) return false;
      if (_unsolvedOnly &&
          c.puzzleCount > 0 &&
          (_solved[c.id] ?? 0) >= c.puzzleCount) {
        return false;
      }
      if (_type != null && !_withType.contains(c.id)) return false;
      if (c.rating < _ratingRange.start || c.rating > _ratingRange.end) {
        return false;
      }
      final avg = _avgRanks[c.id];
      if (_rankRange != const RangeValues(0, 38)) {
        if (avg == null) return false;
        if (avg < _rankRange.start || avg > _rankRange.end) return false;
      }
      return true;
    }).toList();
    switch (_sort) {
      case _Sort.rating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
      case _Sort.popular:
        list.sort((a, b) => b.ratingCount.compareTo(a.ratingCount));
      case _Sort.level:
        list.sort(
          (a, b) => (_avgRanks[a.id] ?? 99).compareTo(_avgRanks[b.id] ?? 99),
        );
      case _Sort.progress:
        double fraction(PuzzleCollection c) =>
            c.puzzleCount == 0 ? 0 : (_solved[c.id] ?? 0) / c.puzzleCount;
        list.sort((a, b) => fraction(b).compareTo(fraction(a)));
    }
    return list;
  }

  Future<void> _toggleFavorite(int collectionId) async {
    final favorite = !_favorites.contains(collectionId);
    await widget.user.setFavoriteCollection(collectionId, favorite);
    setState(() {
      favorite ? _favorites.add(collectionId) : _favorites.remove(collectionId);
    });
  }

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      // landscape or a big font would clip the sheet, and it must still scroll
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          void both(void Function() f) {
            setSheet(f);
            setState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sliderTitle(
                      context,
                      AppLocalizations.of(context)!.filterLevel,
                      '${rankLabel(_rankRange.start.round())}'
                      ' \u2192 ${rankLabel(_rankRange.end.round())}',
                    ),
                    RangeSlider(
                      values: _rankRange,
                      min: 0,
                      max: 38,
                      divisions: 38,
                      labels: RangeLabels(
                        rankLabel(_rankRange.start.round()),
                        rankLabel(_rankRange.end.round()),
                      ),
                      // the bubble only shows while dragging, talkback needs this
                      semanticFormatterCallback: (v) => rankLabel(v.round()),
                      onChanged: (v) => both(() => _rankRange = v),
                    ),
                    _sliderTitle(
                      context,
                      AppLocalizations.of(context)!.filterCommunityRating,
                      '★ ${_ratingRange.start.toStringAsFixed(1)}'
                      ' \u2192 ★ ${_ratingRange.end.toStringAsFixed(1)}',
                    ),
                    RangeSlider(
                      values: _ratingRange,
                      min: 3,
                      max: 5,
                      divisions: 20,
                      labels: RangeLabels(
                        '★ ${_ratingRange.start.toStringAsFixed(1)}',
                        '★ ${_ratingRange.end.toStringAsFixed(1)}',
                      ),
                      semanticFormatterCallback: (v) =>
                          '★ ${v.toStringAsFixed(1)}',
                      onChanged: (v) => both(() => _ratingRange = v),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FilterChip(
                          label: Text(
                            AppLocalizations.of(context)!.unsolvedOnly,
                          ),
                          selected: _unsolvedOnly,
                          onSelected: (v) => both(() => _unsolvedOnly = v),
                        ),
                      ),
                    ),
                    if (_types.isNotEmpty) ...[
                      Text(
                        AppLocalizations.of(context)!.filterType,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final t in _types)
                            FilterChip(
                              label: Text(
                                puzzleTypeName(
                                  AppLocalizations.of(context)!,
                                  t,
                                ),
                              ),
                              selected: _type == t,
                              onSelected: (on) async {
                                await _setType(on ? t : null);
                                setSheet(() {});
                              },
                            ),
                        ],
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => both(() {
                          _rankRange = const RangeValues(0, 38);
                          _ratingRange = const RangeValues(3, 5);
                          _unsolvedOnly = false;
                          _type = null;
                          _withType = const {};
                        }),
                        child: Text(AppLocalizations.of(context)!.reset),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // the value has to stay on screen, the slider bubble dies on release
  Widget _sliderTitle(BuildContext context, String title, String value) => Row(
    children: [
      Text(title, style: Theme.of(context).textTheme.titleSmall),
      const Spacer(),
      Text(value, style: Theme.of(context).textTheme.labelMedium),
    ],
  );

  PopupMenuItem<_Sort> _sortItem(_Sort value, String label) => PopupMenuItem(
    value: value,
    child: Semantics(
      selected: _sort == value,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: _sort == value ? const Icon(Icons.check, size: 18) : null,
          ),
          Text(label),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );

  Widget _collectionTile(BuildContext context, PuzzleCollection c) {
    final l10n = AppLocalizations.of(context)!;
    final avg = _avgRanks[c.id];
    final solved = _solved[c.id] ?? 0;
    final favorite = _favorites.contains(c.id);
    final parts = [
      l10n.puzzleCount(c.puzzleCount),
      '★ ${c.rating.toStringAsFixed(1)}',
      if (avg != null) '~${rankLabel(avg.round())}',
      if (solved > 0) l10n.solvedCount(solved, c.puzzleCount),
    ];
    return ListTile(
      title: Text(_name(c), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(parts.join(' • ')),
      trailing: IconButton(
        tooltip: favorite ? l10n.removeFromFavorites : l10n.addToFavorites,
        icon: Icon(
          favorite ? Icons.star : Icons.star_border,
          color: favorite ? Theme.of(context).colorScheme.primary : null,
        ),
        onPressed: () => _toggleFavorite(c.id),
      ),
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PuzzleListScreen(
              repo: widget.repo,
              user: widget.user,
              collection: c,
              type: _type,
            ),
          ),
        );
        _load();
      },
    );
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final collections = _collections;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.collections),
        actions: [
          IconButton(
            tooltip: l10n.favoritesOnly,
            isSelected: _favoritesOnly,
            icon: Icon(_favoritesOnly ? Icons.star : Icons.star_border),
            onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
          ),
          IconButton(
            tooltip: l10n.filters,
            isSelected: _filtersActive,
            icon: Icon(
              Icons.tune,
              color: _filtersActive
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            onPressed: () {
              // the keyboard would cover half the results underneath
              _searchFocus.unfocus();
              _openFilters();
            },
          ),
          PopupMenuButton<_Sort>(
            tooltip: l10n.sort,
            icon: const Icon(Icons.sort),
            onOpened: _searchFocus.unfocus,
            onSelected: (s) {
              setState(() => _sort = s);
              // the closing menu hands focus back to the field: the
              // keyboard has to be pushed away after that frame
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _searchFocus.unfocus(),
              );
            },
            itemBuilder: (_) => [
              _sortItem(_Sort.rating, l10n.sortBestRated),
              _sortItem(_Sort.popular, l10n.sortMostPopular),
              _sortItem(_Sort.level, l10n.sortEasiest),
              _sortItem(_Sort.progress, l10n.sortMostSolved),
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
                    focusNode: _searchFocus,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.searchCollections,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final visible = _visible();
                      final showRec = _search.trim().isEmpty && !_favoritesOnly;
                      final rec = showRec
                          ? _recommended()
                          : const <PuzzleCollection>[];
                      final headers = rec.isEmpty ? 0 : 2;
                      final recIds = {for (final c in rec) c.id};
                      // the same rows twice on one screen reads as a bug
                      final rest = rec.isEmpty
                          ? visible
                          : visible
                                .where((c) => !recIds.contains(c.id))
                                .toList();
                      if (visible.isEmpty && rec.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              _favoritesOnly
                                  ? l10n.noFavoriteYet
                                  : l10n.noCollectionFound,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        );
                      }
                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
                              // counted before the dedup: it answers "how
                              // many match", not "how many rows are below"
                              child: Text(
                                l10n.collectionCount(visible.length),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView.builder(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: rest.length + rec.length + headers,
                              itemBuilder: (context, i) {
                                if (rec.isNotEmpty) {
                                  if (i == 0) {
                                    return _header(
                                      context,
                                      l10n.recommendedForYou(
                                        ratingLabel(_rating!),
                                      ),
                                    );
                                  }
                                  if (i <= rec.length) {
                                    return _collectionTile(context, rec[i - 1]);
                                  }
                                  if (i == rec.length + 1) {
                                    return _header(
                                      context,
                                      l10n.allCollections,
                                    );
                                  }
                                  return _collectionTile(
                                    context,
                                    rest[i - rec.length - 2],
                                  );
                                }
                                return _collectionTile(context, rest[i]);
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
