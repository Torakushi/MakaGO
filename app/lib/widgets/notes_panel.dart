import 'package:flutter/material.dart';

class NotesPanel extends StatelessWidget {
  final String? description;
  final List<String> notes;

  const NotesPanel({super.key, this.description, this.notes = const []});

  @override
  Widget build(BuildContext context) {
    if (description == null && notes.isEmpty) return const SizedBox.shrink();
    final style = Theme.of(context).textTheme.bodySmall;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 110),
      child: SingleChildScrollView(
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (description != null)
              Text(description!,
                  style: style?.copyWith(
                      color: Theme.of(context).colorScheme.outline)),
            for (final note in notes)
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
