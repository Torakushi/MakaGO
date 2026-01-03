import 'package:flutter/material.dart';

class NotesPanel extends StatelessWidget {
  final String? description;
  final List<String> notes;

  const NotesPanel({super.key, this.description, this.notes = const []});

  List<String> _deduped() {
    final out = <String>[];
    for (final note in notes) {
      if (out.isEmpty || out.last != note) out.add(note);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (description == null && notes.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context)
        .textTheme
        .bodyLarge
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: SingleChildScrollView(
        reverse: true,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (description != null) Text(description!, style: style),
            for (final note in _deduped())
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(note,
                    style: style?.copyWith(fontStyle: FontStyle.italic)),
              ),
          ],
        ),
      ),
    );
  }
}
