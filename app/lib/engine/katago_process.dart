import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'katago_client.dart';

// spike-tuned on the pixel 8a: 8 search threads win over 4 by 2x
String analysisConfig() {
  final threads = min(8, max(2, Platform.numberOfProcessors - 1));
  return '''
logToStderr = false
reportAnalysisWinratesAs = BLACK
numAnalysisThreads = 1
numSearchThreadsPerAnalysisThread = $threads
nnMaxBatchSize = $threads
nnCacheSizePowerOfTwo = 17
nnMutexPoolSizePowerOfTwo = 14
''';
}

// android only runs executables from nativeLibraryDir, where the installer
// put the engine shipped as libkatago.so
Future<String?> engineBinaryPath() async {
  if (!Platform.isAndroid) return null;
  const channel = MethodChannel('makago/pack');
  final dir = await channel.invokeMethod<String>('nativeLibDir');
  if (dir == null) return null;
  final path = '$dir/libkatago.so';
  return File(path).existsSync() ? path : null;
}

class ProcessTransport implements KatagoTransport {
  final String binary;
  final String networkPath;
  Process? _process;
  Stream<String>? _lines;

  ProcessTransport({required this.binary, required this.networkPath});

  @override
  Future<void> start() async {
    final support = await getApplicationSupportDirectory();
    final config = File('${support.path}/katago-analysis.cfg');
    await config.writeAsString(analysisConfig(), flush: true);
    _process = await Process.start(binary, [
      'analysis',
      '-config',
      config.path,
      '-model',
      networkPath,
    ]);
    _process!.stderr.drain<void>();
    _lines = _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
  }

  @override
  Stream<String> get lines => _lines!;

  @override
  void send(String line) => _process?.stdin.writeln(line);

  @override
  void kill() {
    _process?.kill();
    _process = null;
  }
}
