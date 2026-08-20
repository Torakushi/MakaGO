import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../domain/lexicon.dart';
import '../l10n/app_localizations.dart';
import '../screens/lexicon_screen.dart';

// puzzle text with the known go terms underlined and tappable
class GoText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final List<LexiconEntry> lexicon;

  const GoText(this.text, {super.key, this.style, this.lexicon = const []});

  @override
  Widget build(BuildContext context) {
    if (lexicon.isEmpty) return Text(text, style: style);
    final hits = _findTerms(text, lexicon);
    if (hits.isEmpty) return Text(text, style: style);

    final linkStyle = (style ?? const TextStyle()).copyWith(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      color: Theme.of(context).colorScheme.primary,
    );
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (start, end, entry) in hits) {
      if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
      spans.add(
        TextSpan(
          text: text.substring(start, end),
          style: linkStyle,
          recognizer: TapGestureRecognizer()
            ..onTap = () => _open(context, entry),
        ),
      );
      at = end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(style: style, children: spans));
  }

  void _open(BuildContext context, LexiconEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.name, style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(entry.short, style: Theme.of(sheet).textTheme.bodyLarge),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          LexiconEntryScreen(entry: entry, all: lexicon),
                    ),
                  );
                },
                child: Text(AppLocalizations.of(sheet)!.readMore),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _isWordChar(String c) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(c);

// longest spelling first so hasamitsuke wins over hasami, and never inside
// a word, a url or a coordinate like D4
List<(int, int, LexiconEntry)> _findTerms(
  String text,
  List<LexiconEntry> lexicon,
) {
  final lower = text.toLowerCase();
  final taken = List<bool>.filled(text.length, false);
  final urls = RegExp(r'https?://\S+|www\.\S+');
  for (final m in urls.allMatches(lower)) {
    for (var i = m.start; i < m.end; i++) {
      taken[i] = true;
    }
  }
  final hits = <(int, int, LexiconEntry)>[];
  final entries = [...lexicon]
    ..sort(
      (a, b) => b.spellings.first.length.compareTo(a.spellings.first.length),
    );
  for (final e in entries) {
    for (final word in e.spellings) {
      var from = 0;
      while (true) {
        final i = lower.indexOf(word, from);
        if (i < 0) break;
        final end = i + word.length;
        from = end;
        if (i > 0 && _isWordChar(text[i - 1])) continue;
        if (end < text.length && _isWordChar(text[end])) continue;
        if (taken.getRange(i, end).any((t) => t)) continue;
        for (var k = i; k < end; k++) {
          taken[k] = true;
        }
        hits.add((i, end, e));
      }
    }
  }
  hits.sort((a, b) => a.$1.compareTo(b.$1));
  return hits;
}
