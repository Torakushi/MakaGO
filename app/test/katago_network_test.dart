import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:makago/data/katago_network.dart';

void main() {
  late Directory dir;
  final bytes = Uint8List.fromList(List.generate(64, (i) => i));
  final known = [
    KatagoNetwork('t1', sha256.convert(bytes).toString(), 't1 (tiny)'),
  ];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('makago_net');
  });

  tearDown(() => dir.delete(recursive: true));

  test('only a pinned sha-256 matches', () {
    expect(matchNetwork(bytes, known: known)!.id, 't1');
    expect(matchNetwork(Uint8List.fromList([1, 2, 3]), known: known), isNull);
    // the real list refuses arbitrary bytes too
    expect(matchNetwork(bytes), isNull);
  });

  test('a known network is installed and scanned back', () async {
    final net = await importNetworkBytes(dir, bytes, known: known);
    expect(net.id, 't1');
    final file = scanNetwork(dir, known: known);
    expect(file!.path, '${dir.path}/katago-net-t1.bin.gz');
    expect(await file.readAsBytes(), bytes);
  });

  test('unknown bytes are refused and leave nothing behind', () async {
    await expectLater(
      importNetworkBytes(dir, Uint8List.fromList([9, 9, 9]), known: known),
      throwsFormatException,
    );
    expect(scanNetwork(dir, known: known), isNull);
    expect(dir.listSync(), isEmpty);
  });

  test('an empty directory scans to nothing', () {
    expect(scanNetwork(Directory('${dir.path}/absent'), known: known), isNull);
  });
}
