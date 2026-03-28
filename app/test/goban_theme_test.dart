import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/goban/goban_theme.dart';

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
    expect(GobanTheme.all.map((t) => t.id).toSet().length, GobanTheme.all.length);
    for (final t in GobanTheme.all) {
      expect(t.wood, isNot(t.line), reason: '${t.id}: lines vanish');
      expect(t.markOnWhite, isNot(t.wood), reason: '${t.id}: marks vanish');
    }
  });
}
