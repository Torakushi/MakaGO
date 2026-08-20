import 'dart:math';

import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/goban/goban_theme.dart';

double _channel(double v) =>
    v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

// what a shape drawn over another colour needs to stay visible
const _minShape = 3.0;

void main() {
  late UserRepository user;

  setUp(() async {
    sqfliteFfiInit();
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() => user.db.close());

  test('the board theme defaults to kaya and survives a restart', () async {
    expect((await gobanThemeSetting(user)).id, 'kaya');

    await user.setStringSetting(UserRepository.settingGobanTheme, 'slate');
    expect((await gobanThemeSetting(user)).id, 'slate');
  });

  test('an unknown stored theme falls back on kaya', () {
    expect(GobanTheme.byId('driftwood').id, 'kaya');
    expect(GobanTheme.byId(null).id, 'kaya');
  });

  test('every preset is distinct and readable', () {
    expect(
      GobanTheme.all.map((t) => t.id).toSet().length,
      GobanTheme.all.length,
    );
    for (final t in GobanTheme.all) {
      expect(t.wood, isNot(t.line), reason: '${t.id}: lines vanish');
      expect(t.markOnWhite, isNot(t.wood), reason: '${t.id}: marks vanish');
    }
  });

  test('the waiting stone mark is visible on its own wood', () {
    for (final t in GobanTheme.all) {
      expect(
        contrast(t.ghostMark, t.wood),
        greaterThan(_minShape),
        reason: t.id,
      );
    }
  });

  test('the hint ring is visible on its own wood', () {
    for (final t in GobanTheme.all) {
      expect(
        contrast(t.hintMark, t.wood),
        greaterThan(_minShape),
        reason: t.id,
      );
    }
  });

  test('marks stay readable on a white stone', () {
    for (final t in GobanTheme.all) {
      expect(
        contrast(t.markOnWhite, Colors.white),
        greaterThan(_minShape),
        reason: t.id,
      );
    }
  });
}
