import 'package:flutter/material.dart';

import '../domain/lexicon.dart';
import '../l10n/app_localizations.dart';
import 'go_text.dart';

class NotesPanel extends StatefulWidget {
  final String? description;
  final List<String> notes;
  final Map<String, String> translations;
  final List<LexiconEntry> lexicon;

  const NotesPanel({
    super.key,
    this.description,
    this.notes = const [],
    this.translations = const {},
    this.lexicon = const [],
  });

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  bool _showOriginal = false;
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(NotesPanel old) {
    super.didUpdateWidget(old);
    if (old.description != widget.description) _showOriginal = false;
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
    if (!_hasTranslation) return texts;
    final l10n = AppLocalizations.of(context)!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: texts),
        IconButton(
          tooltip: _showOriginal ? l10n.showTranslation : l10n.showOriginal,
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
  }
}
