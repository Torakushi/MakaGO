import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:makago/data/puzzle_repository.dart' show textHash;
import 'package:makago/engine/move_tree.dart';

void main() {
  // mirror of the norm.rs tests in ogs-seed, keep both in sync
  test('cleanText matches norm::clean in ogs-seed', () {
    expect(MoveNode.cleanText('<b>WRONG!</b>'), 'WRONG!');
    expect(
      MoveNode.cleanText('line one<br>line two &amp; more'),
      'line one\nline two & more',
    );
    expect(MoveNode.cleanText('<b></b>'), isNull); // rust gives "", app null
    expect(MoveNode.cleanText('  spaced  '), 'spaced');
    expect(MoveNode.cleanText('a<br/>b'), 'a\nb');
    expect(MoveNode.cleanText('a<BR />b'), 'a\nb');
  });

  test('textHash gives the same hex as norm::hash in ogs-seed', () {
    expect(
      textHash(MoveNode.cleanText('<b>WRONG!</b>')!),
      '959e683ca7563084990398c3c9f0507b29ddce4571dcc2c439aad6131151f983',
    );
    expect(
      textHash(MoveNode.cleanText('line one<br>line two &amp; more')!),
      'bc5c7aa762e06f7747e047c4bcce881929f1c7885dd3b2891f9646a51bb641c8',
    );
    expect(
      textHash(MoveNode.cleanText('  spaced  ')!),
      '4cf28831d09470e8185fbb6ace85c0ae1238bebb05972737d6422c7ff8783cce',
    );
    expect(
      textHash(MoveNode.cleanText('a<br/>b')!),
      '7e18f737311b2dc3b2f269dd78396b0351f14fb66efa879f768cb23181883c78',
    );
  });

  test('allTexts collects every note in the tree', () {
    final root = MoveNode.fromJson({
      'text': 'root note',
      'branches': [
        {
          'x': 1,
          'y': 1,
          'text': '<b>WRONG!</b>',
          'branches': [
            {'x': 2, 'y': 2, 'text': 'deep'},
          ],
        },
        {'x': 3, 'y': 3, 'text': 'WRONG!'},
        {'x': 4, 'y': 4},
      ],
    });
    expect(root.allTexts(), {'root note', 'WRONG!', 'deep'});
  });

  test('html in ogs move comments is stripped', () {
    final root = MoveNode.fromJson({
      'branches': [
        {'x': 1, 'y': 1, 'text': '<b>WRONG!</b>', 'wrong_answer': true},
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

  // same trees as solvable_agrees_with_the_app_engine on the seed side
  test('solutionLine agrees with the seed solvable column', () {
    bool solvable(String json) => MoveNode.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    ).solutionLine().any((n) => n.correctAnswer);

    expect(
      solvable(
        '{"x":-1,"y":-1,"branches":[{"x":0,"y":0,"correct_answer":true}]}',
      ),
      isTrue,
    );
    expect(
      solvable(
        '{"x":-1,"y":-1,"branches":[{"x":0,"y":0,"branches":['
        '{"x":1,"y":1,"branches":[{"x":2,"y":2,"correct_answer":true}]}]}]}',
      ),
      isTrue,
    );
    expect(
      solvable(
        '{"x":-1,"y":-1,"branches":['
        '{"x":9,"y":9,"wrong_answer":true},'
        '{"x":0,"y":0,"correct_answer":true}]}',
      ),
      isTrue,
    );

    expect(solvable('{"x":-1,"y":-1}'), isFalse);
    expect(solvable('{"x":-1,"y":-1,"branches":[]}'), isFalse);
    expect(
      solvable(
        '{"x":-1,"y":-1,"branches":[{"x":0,"y":0,'
        '"branches":[{"x":1,"y":1}]}]}',
      ),
      isFalse,
    );
    expect(
      solvable(
        '{"x":-1,"y":-1,"branches":[{"x":0,"y":0,"wrong_answer":true,'
        '"branches":[{"x":1,"y":1,"correct_answer":true}]}]}',
      ),
      isFalse,
    );
  });
}
