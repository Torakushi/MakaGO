import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/language_packs.dart';
import 'package:makago/data/puzzle_repository.dart';

import 'fixtures/test_db.dart';

Future<Uint8List> packBytes(List<(String, String, String)> rows) async {
  final dir = await Directory.systemTemp.createTemp('makago_pack');
  final path = '${dir.path}/pack.db';
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await db.execute(
    'CREATE TABLE translations '
    '(lang TEXT NOT NULL, hash TEXT NOT NULL, translation TEXT NOT NULL, '
    'PRIMARY KEY (lang, hash))',
  );
  for (final (lang, hash, translation) in rows) {
    await db.insert('translations', {
      'lang': lang,
      'hash': hash,
      'translation': translation,
    });
  }
  await db.close();
  final bytes = await File(path).readAsBytes();
  await dir.delete(recursive: true);
  return bytes;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('makago_docs');
  });

  tearDown(() => dir.delete(recursive: true));

  test('a gzipped pack is validated, installed and scanned back', () async {
    final bytes = await packBytes([('ja', textHash('WRONG!'), '違う！')]);
    final gz = Uint8List.fromList(GZipEncoder().encode(bytes));

    final lang = await importPackBytes(databaseFactoryFfi, dir, gz);
    expect(lang, 'ja');
    expect(scanPacks(dir), {'ja': '${dir.path}/makago-lang-ja.db'});
  });

  test('garbage and multi language files are refused and cleaned up', () async {
    await expectLater(
      importPackBytes(
        databaseFactoryFfi,
        dir,
        Uint8List.fromList([1, 2, 3, 4]),
      ),
      throwsFormatException,
    );
    final twoLangs = await packBytes([('ja', 'h1', 'a'), ('de', 'h1', 'b')]);
    await expectLater(
      importPackBytes(databaseFactoryFfi, dir, twoLangs),
      throwsFormatException,
    );
    expect(scanPacks(dir), isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test(
    'an installed pack answers translationsFor and can be removed',
    () async {
      final repo = PuzzleRepository(await openFixtureDb());
      final bytes = await packBytes([('ja', textHash('WRONG!'), '違う！')]);
      final lang = await importPackBytes(databaseFactoryFfi, dir, bytes);
      final packDb = await databaseFactoryFfi.openDatabase(
        scanPacks(dir)[lang]!,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      repo.addPack(lang, packDb);

      expect(await repo.translationLanguages(), {'fr', 'ja'});
      expect(await repo.translationsFor('ja', {'WRONG!'}), {'WRONG!': '違う！'});
      // the embedded fr keeps working next to the pack
      expect(await repo.translationsFor('fr', {'WRONG!'}), {
        'WRONG!': 'FAUX !',
      });

      await repo.removePack('ja');
      expect(await repo.translationLanguages(), {'fr'});
      expect(await repo.translationsFor('ja', {'WRONG!'}), isEmpty);
      await repo.db.close();
    },
  );
}
