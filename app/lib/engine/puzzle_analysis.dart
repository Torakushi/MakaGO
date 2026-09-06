import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../data/katago_network.dart';
import '../goban/board.dart';
import 'katago_client.dart';
import 'katago_process.dart';

// katago on a finished puzzle: the engine and the imported network are the
// free board ones, the query is fenced to the stones region so the reading
// stays local instead of taking the biggest empty point
class PuzzleAnalysis {
  KatagoClient? _client;
  String? _enginePath;
  String? _networkPath;
  final KatagoClient? testClient;

  PuzzleAnalysis({this.testClient});

  bool get available =>
      testClient != null || (_enginePath != null && _networkPath != null);

  Future<void> init() async {
    if (testClient != null) return;
    try {
      _enginePath = await engineBinaryPath();
      if (_enginePath == null) return;
      _networkPath = scanNetwork(
        await getApplicationDocumentsDirectory(),
      )?.path;
    } on MissingPluginException {
      _enginePath = null;
    }
  }

  // the settings screen can delete the network while a puzzle sits behind
  bool gone() {
    if (testClient != null) return false;
    final path = _networkPath;
    return path == null || !File(path).existsSync();
  }

  Future<AnalysisResult?> analyse({
    required Board board,
    required Stone toPlay,
    required int maxVisits,
  }) {
    final client =
        testClient ??
        (_client ??= KatagoClient(
          ProcessTransport(binary: _enginePath!, networkPath: _networkPath!),
        ));
    final region = board.regionOfInterest(margin: 2);
    final avoid = <Point<int>>[
      for (var y = 0; y < board.height; y++)
        for (var x = 0; x < board.width; x++)
          if (x < region.left ||
              x > region.right ||
              y < region.top ||
              y > region.bottom)
            Point(x, y),
    ];
    return client.analyse(
      board: board,
      toPlay: toPlay,
      rules: 'chinese',
      komi: 7.5,
      maxVisits: maxVisits,
      includeOwnership: false,
      avoid: avoid,
    );
  }

  void dispose() {
    _client?.dispose();
    _client = null;
  }
}
