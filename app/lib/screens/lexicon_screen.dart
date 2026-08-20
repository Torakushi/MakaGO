import 'dart:math';

import 'package:flutter/material.dart';

import '../domain/lexicon.dart';
import '../goban/board.dart';
import '../goban/goban_view.dart';
import '../l10n/app_localizations.dart';
import '../widgets/go_text.dart';

class LexiconScreen extends StatefulWidget {
  const LexiconScreen({super.key});

  @override
  State<LexiconScreen> createState() => _LexiconScreenState();
}

class _LexiconScreenState extends State<LexiconScreen> {
  List<LexiconEntry>? _entries;
  String _search = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Localizations.localeOf(context).languageCode;
    loadLexicon(lang).then((e) {
      if (mounted) setState(() => _entries = e);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final entries = _entries;
    final needle = _search.trim().toLowerCase();
    final visible = entries == null
        ? const <LexiconEntry>[]
        : entries
              .where(
                (e) =>
                    needle.isEmpty ||
                    e.name.toLowerCase().contains(needle) ||
                    e.short.toLowerCase().contains(needle),
              )
              .toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.lexicon)),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: l10n.searchTerms,
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                if (visible.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          l10n.noTermFound,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ),
                if (visible.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: visible.length,
                      itemBuilder: (context, i) {
                        final e = visible[i];
                        return ListTile(
                          title: Text(e.name),
                          subtitle: Text(e.short),
                          trailing: e.diagram == null
                              ? null
                              : const Icon(Icons.grid_on, size: 18),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  LexiconEntryScreen(entry: e, all: entries),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class LexiconEntryScreen extends StatelessWidget {
  final LexiconEntry entry;
  final List<LexiconEntry> all;

  const LexiconEntryScreen({
    super.key,
    required this.entry,
    this.all = const [],
  });

  @override
  Widget build(BuildContext context) {
    // never link a term to itself
    final others = all.where((e) => e.id != entry.id).toList();
    return Scaffold(
      appBar: AppBar(title: Text(entry.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GoText(
            entry.short,
            style: Theme.of(context).textTheme.titleMedium,
            lexicon: others,
          ),
          const SizedBox(height: 16),
          if (entry.diagram != null) ...[
            LexiconDiagramView(diagram: entry.diagram!),
            const SizedBox(height: 16),
          ],
          GoText(
            entry.long,
            style: Theme.of(context).textTheme.bodyLarge,
            lexicon: others,
          ),
        ],
      ),
    );
  }
}

class LexiconDiagramView extends StatefulWidget {
  final LexiconDiagram diagram;

  const LexiconDiagramView({super.key, required this.diagram});

  @override
  State<LexiconDiagramView> createState() => _LexiconDiagramViewState();
}

class _LexiconDiagramViewState extends State<LexiconDiagramView> {
  late Board _board = widget.diagram.board;
  int _played = 0;

  Stone get _toPlay => _played.isEven
      ? widget.diagram.first
      : (widget.diagram.first == Stone.black ? Stone.white : Stone.black);

  bool get _interactive =>
      widget.diagram.tryMoves > 0 && _played < widget.diagram.tryMoves;

  // points the diagram marks as empty: the move it wants you to find
  List<Point<int>> get _wanted => [
    for (final m in widget.diagram.marks)
      if (!widget.diagram.board.stones.containsKey(m.point)) m.point,
  ];

  void _play(Point<int> p) {
    // the first move is guided when the diagram points at one, then it is free
    if (_played == 0 && _wanted.isNotEmpty && !_wanted.contains(p)) return;
    final next = _board.place(p, _toPlay);
    final (_, alive) = next.groupWithLiberty(p);
    if (!alive) return;
    setState(() {
      _board = next;
      _played++;
    });
  }

  void _reset() => setState(() {
    _board = widget.diagram.board;
    _played = 0;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final playable = widget.diagram.tryMoves > 0;
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: GobanView(
            board: _board,
            marks: _played == 0 ? widget.diagram.marks : const [],
            toPlay: _toPlay,
            zoomed: false,
            tapDirect: true,
            onPlay: _interactive ? _play : null,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.diagram.caption,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (playable)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _interactive ? l10n.tapToTry : l10n.tryDone,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              if (_played > 0)
                TextButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.replay, size: 18),
                  label: Text(l10n.reset),
                ),
            ],
          ),
      ],
    );
  }
}
