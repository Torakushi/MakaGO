import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:makago/widgets/notes_panel.dart';

void main() {
  final longText = List.generate(60, (i) => 'line $i of the story').join('\n');

  Widget wrap(Widget child) => MaterialApp(
    home: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  );

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position;

  testWidgets('a long description starts at the top', (tester) async {
    await tester.pumpWidget(wrap(NotesPanel(description: longText)));
    await tester.pump();

    expect(position(tester).maxScrollExtent, greaterThan(0));
    // the first line sits inside the viewport, not scrolled away above it
    final viewportTop = tester.getTopLeft(find.byType(SingleChildScrollView));
    final contentTop = tester.getTopLeft(find.byType(Column));
    expect(contentTop.dy, greaterThanOrEqualTo(viewportTop.dy));
  });

  testWidgets('a new note scrolls into view', (tester) async {
    await tester.pumpWidget(wrap(NotesPanel(description: longText)));
    await tester.pump();
    expect(position(tester).pixels, 0);

    await tester.pumpWidget(
      wrap(NotesPanel(description: longText, notes: const ['White answers'])),
    );
    await tester.pump();

    final pos = position(tester);
    expect(pos.pixels, pos.maxScrollExtent);
    expect(pos.maxScrollExtent, greaterThan(0));
  });
}
