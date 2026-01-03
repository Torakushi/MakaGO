import 'package:flutter_test/flutter_test.dart';

import 'package:makago/engine/move_tree.dart';

void main() {
  test('html in ogs move comments is stripped', () {
    final root = MoveNode.fromJson({
      'branches': [
        {
          'x': 1,
          'y': 1,
          'text': '<b>WRONG!</b>',
          'wrong_answer': true,
        },
        {
          'x': 2,
          'y': 2,
          'text': 'line one<br>line two &amp; more',
          'correct_answer': true,
        },
        {'x': 3, 'y': 3, 'text': '<b></b>'},
      ],
    });
    expect(root.branches[0].text, 'WRONG!');
    expect(root.branches[1].text, 'line one\nline two & more');
    expect(root.branches[2].text, isNull);
  });

  test('board marks are parsed from ogs nodes', () {
    final root = MoveNode.fromJson({
      'marks': [
        {
          'x': 0,
          'y': 1,
          'marks': {'triangle': true},
        },
        {
          'x': 2,
          'y': 3,
          'marks': {'letter': 'A'},
        },
        {
          'x': 4,
          'y': 5,
          'marks': {'transient_letter': 'B'},
        },
        {
          'x': -1,
          'y': 0,
          'marks': {'square': true},
        },
      ],
      'branches': [
        {'x': 1, 'y': 1, 'correct_answer': true},
      ],
    });
    expect(root.marks.length, 3);
    expect(root.marks[0].symbol, 'triangle');
    expect(root.marks[0].isLetter, isFalse);
    expect(root.marks[1].symbol, 'A');
    expect(root.marks[1].isLetter, isTrue);
    expect(root.marks[2].symbol, 'B');
    expect(root.branches.single.marks, isEmpty);
  });
}
