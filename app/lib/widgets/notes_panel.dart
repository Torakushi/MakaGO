import 'package:flutter/material.dart';

import '../domain/lexicon.dart';
import '../l10n/app_localizations.dart';
import 'go_text.dart';

class NotesPanel extends StatefulWidget {
  final String? description;
  final List<String> notes;
  final Map<String, String> translations;
  final List<LexiconEntry> lexicon;
  // folds the texts behind a header, unfolding is per puzzle
  final bool startCollapsed;

  const NotesPanel({
    super.key,
    this.description,
    this.notes = const [],
    this.translations = const {},
    this.lexicon = const [],
    this.startCollapsed = false,
  });

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  bool _showOriginal = false;
  late bool _expanded = !widget.startCollapsed;
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(NotesPanel old) {
    super.didUpdateWidget(old);
    if (old.description != widget.description) {
      _showOriginal = false;
      _expanded = !widget.startCollapsed;
    }
    // a new note lands at the bottom, keep it in view
    if (widget.notes.length > old.notes.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _display(String text) =>
      _showOriginal ? text : widget.translations[text] ?? text;

  bool get _hasTranslation =>
      widget.translations.containsKey(widget.description) ||
      widget.notes.any(widget.translations.containsKey);

  List<String> _deduped() {
    final out = <String>[];
    for (final note in widget.notes.map(_display)) {
      if (out.isEmpty || out.last != note) out.add(note);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final description = widget.description;
    if (description == null && widget.notes.isEmpty) {
      return const SizedBox.shrink();
    }
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final texts = ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (description != null)
              GoText(
                _display(description),
                style: style,
                lexicon: widget.lexicon,
              ),
            for (final note in _deduped())
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: GoText(
                  note,
                  style: style?.copyWith(fontStyle: FontStyle.italic),
                  lexicon: widget.lexicon,
                ),
              ),
          ],
        ),
      ),
    );
    final l10n = AppLocalizations.of(context)!;
    final body = !_hasTranslation
        ? texts
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: texts),
              IconButton(
                tooltip: _showOriginal
                    ? l10n.showTranslation
                    : l10n.showOriginal,
                iconSize: 18,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.translate,
                  color: _showOriginal
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                ),
                onPressed: () => setState(() => _showOriginal = !_showOriginal),
              ),
            ],
          );
    if (!widget.startCollapsed) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _expanded ? Icons.expand_more : Icons.chevron_right,
                  size: 18,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    l10n.puzzleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) body,
      ],
    );
  }
}
