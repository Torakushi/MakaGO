import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/widgets/notes_panel.dart';

void main() {
  final longText = List.generate(60, (i) => 'line $i of the story').join('\n');

  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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

  testWidgets('the folded panel opens by hand and refolds on the next puzzle', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const NotesPanel(description: 'kill the corner', startCollapsed: true),
      ),
    );
    expect(find.text('kill the corner'), findsNothing);

    await tester.tap(find.text('Puzzle text'));
    await tester.pump();
    expect(find.text('kill the corner'), findsOneWidget);

    // a new description means a new puzzle, back behind the header
    await tester.pumpWidget(
      wrap(
        const NotesPanel(description: 'save the group', startCollapsed: true),
      ),
    );
    expect(find.text('save the group'), findsNothing);
    expect(find.text('Puzzle text'), findsOneWidget);
  });

  testWidgets('without the setting the panel shows its text directly', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const NotesPanel(description: 'plain goal')));
    expect(find.text('plain goal'), findsOneWidget);
    expect(find.text('Puzzle text'), findsNothing);
  });
}
