import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/language.dart';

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

  test('puzzle texts follow the app language by default', () async {
    await user.setStringSetting(UserRepository.settingLanguage, 'fr');
    expect(await effectivePuzzleLanguage(user), 'fr');

    await user.setStringSetting(
      UserRepository.settingPuzzleLanguage,
      puzzleLanguageApp,
    );
    expect(await effectivePuzzleLanguage(user), 'fr');
  });

  test('puzzle texts can be forced to original or another language', () async {
    await user.setStringSetting(UserRepository.settingLanguage, 'fr');
    await user.setStringSetting(
      UserRepository.settingPuzzleLanguage,
      puzzleLanguageOriginal,
    );
    expect(await effectivePuzzleLanguage(user), puzzleLanguageOriginal);

    await user.setStringSetting(UserRepository.settingPuzzleLanguage, 'en');
    expect(await effectivePuzzleLanguage(user), 'en');
  });
}
