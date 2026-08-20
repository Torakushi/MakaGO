import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:sqflite/sqflite.dart';

// one-language dbs from ogs-seed export-pack, kept as makago-lang-<code>.db
// in the documents dir
const packPrefix = 'makago-lang-';

String packFileName(String lang) => '$packPrefix$lang.db';

bool _isGzip(Uint8List b) => b.length > 2 && b[0] == 0x1f && b[1] == 0x8b;

// the pack lang, FormatException if it is not one
Future<String> validatePack(DatabaseFactory factory, String path) async {
  final Database db;
  try {
    db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
  } catch (_) {
    throw const FormatException('not a sqlite file');
  }
  try {
    final table = await db.query(
      'sqlite_master',
      columns: ['name'],
      where: "type = 'table' AND name = 'translations'",
    );
    if (table.isEmpty) throw const FormatException('no translations table');
    final langs = await db.rawQuery('SELECT DISTINCT lang FROM translations');
    if (langs.length != 1) {
      throw FormatException('expected one language, found ${langs.length}');
    }
    return langs.single['lang'] as String;
  } on DatabaseException {
    throw const FormatException('not a sqlite file');
  } finally {
    await db.close();
  }
}

Future<String> importPackBytes(
  DatabaseFactory factory,
  Directory dir,
  Uint8List bytes,
) async {
  final raw = _isGzip(bytes)
      ? Uint8List.fromList(GZipDecoder().decodeBytes(bytes))
      : bytes;
  final temp = File('${dir.path}/$packPrefix.import');
  await temp.writeAsBytes(raw, flush: true);
  try {
    final lang = await validatePack(factory, temp.path);
    await temp.rename('${dir.path}/${packFileName(lang)}');
    return lang;
  } catch (_) {
    await temp.delete();
    rethrow;
  }
}

// lang -> file path of every installed pack
Map<String, String> scanPacks(Directory dir) {
  final out = <String, String>{};
  if (!dir.existsSync()) return out;
  for (final entry in dir.listSync()) {
    final name = entry.uri.pathSegments.last;
    if (entry is! File) continue;
    if (!name.startsWith(packPrefix) || !name.endsWith('.db')) continue;
    final lang = name.substring(packPrefix.length, name.length - 3);
    if (lang.isNotEmpty) out[lang] = entry.path;
  }
  return out;
}
