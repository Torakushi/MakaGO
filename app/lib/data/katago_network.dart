import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';

// android pickers filter on mime and a downloaded .bin.gz often lands as
// octet-stream, so the list stays wide: the sha-256 check refuses wrong
// files anyway
const networkTypeGroup = XTypeGroup(
  label: 'KataGo network',
  extensions: ['gz'],
  mimeTypes: [
    'application/gzip',
    'application/x-gzip',
    'application/octet-stream',
  ],
);

// networks published on the releases page, identified by the sha-256 of the
// file as released. Anything else is refused at import
class KatagoNetwork {
  final String id;
  final String sha256hex;
  final String label;

  const KatagoNetwork(this.id, this.sha256hex, this.label);

  String get fileName => 'katago-net-$id.bin.gz';
}

const knownNetworks = [
  KatagoNetwork(
    'b6',
    'f57fddf4672364d385d6ab177364ab819810d1123e229cb2649c4f337a2160b1',
    'b6 (3.7 MB)',
  ),
];

KatagoNetwork? matchNetwork(
  Uint8List bytes, {
  List<KatagoNetwork> known = knownNetworks,
}) {
  final digest = sha256.convert(bytes).toString();
  for (final net in known) {
    if (net.sha256hex == digest) return net;
  }
  return null;
}

// the installed network file, null when none
File? scanNetwork(Directory dir, {List<KatagoNetwork> known = knownNetworks}) {
  if (!dir.existsSync()) return null;
  for (final net in known) {
    final file = File('${dir.path}/${net.fileName}');
    if (file.existsSync()) return file;
  }
  return null;
}

Future<KatagoNetwork> importNetworkBytes(
  Directory dir,
  Uint8List bytes, {
  List<KatagoNetwork> known = knownNetworks,
}) async {
  final net = matchNetwork(bytes, known: known);
  if (net == null) throw const FormatException('unknown network');
  final temp = File('${dir.path}/katago-net.import');
  await temp.writeAsBytes(bytes, flush: true);
  try {
    await temp.rename('${dir.path}/${net.fileName}');
    return net;
  } catch (_) {
    await temp.delete();
    rethrow;
  }
}
