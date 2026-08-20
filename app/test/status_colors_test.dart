import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:makago/domain/theme.dart';

double _channel(double v) =>
    v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

// the same seed as the app, the card colour is the real one
ColorScheme schemeFor(Brightness brightness) => ColorScheme.fromSeed(
  seedColor: const Color(0xFFDCB35C),
  brightness: brightness,
);

void main() {
  // the status words are text, and text needs more than a shape does
  const minText = 4.5;

  test('solved and failed stay readable on the card of both themes', () {
    for (final brightness in Brightness.values) {
      final card = schemeFor(brightness).surfaceContainerLow;
      expect(
        contrast(solvedColor(brightness), card),
        greaterThan(minText),
        reason: 'solved on $brightness',
      );
      expect(
        contrast(failedColor(brightness), card),
        greaterThan(minText),
        reason: 'failed on $brightness',
      );
    }
  });

  test('solved and failed are told apart by more than the theme', () {
    expect(solvedColor(Brightness.light), isNot(failedColor(Brightness.light)));
    expect(solvedColor(Brightness.dark), isNot(failedColor(Brightness.dark)));
  });
}
