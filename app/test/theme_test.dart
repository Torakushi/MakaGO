import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/theme.dart';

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

  test('the theme follows the system until it is set', () async {
    expect(await themeSetting(user), themeSystem);
    expect(themeModeFor(await themeSetting(user)), ThemeMode.system);

    await user.setStringSetting(UserRepository.settingThemeMode, 'light');
    expect(themeModeFor(await themeSetting(user)), ThemeMode.light);

    await user.setStringSetting(UserRepository.settingThemeMode, 'dark');
    expect(themeModeFor(await themeSetting(user)), ThemeMode.dark);
  });

  test('an unknown stored value falls back on the system', () {
    expect(themeModeFor('sepia'), ThemeMode.system);
  });
}
