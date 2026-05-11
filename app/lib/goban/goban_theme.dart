import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;

import '../data/user_repository.dart';
import '../l10n/app_localizations.dart';

class GobanTheme {
  final String id;
  final Color wood;
  final Color woodDark;
  final Color line;

  // marks drawn on a white stone, they must stay readable on any board
  final Color markOnWhite;

  // the stone waiting for its confirmation tap, never red: red means wrong
  final Color ghostMark;

  // the ring around the hint zone, dark so the shape shows on the wood
  final Color hintMark;

  const GobanTheme({
    required this.id,
    required this.wood,
    required this.woodDark,
    required this.line,
    required this.markOnWhite,
    required this.ghostMark,
    required this.hintMark,
  });

  static const kaya = GobanTheme(
    id: 'kaya',
    wood: Color(0xFFDCB35C),
    woodDark: Color(0xFFC89B45),
    line: Color(0xFF5B4423),
    markOnWhite: Color(0xFF7A2E12),
    ghostMark: Color(0xFF12457A),
    hintMark: Color(0xFF2B0F04),
  );

  static const walnut = GobanTheme(
    id: 'walnut',
    wood: Color(0xFF9C6B3F),
    woodDark: Color(0xFF7E5330),
    line: Color(0xFF2E1B0C),
    markOnWhite: Color(0xFF5A1D0A),
    ghostMark: Color(0xFF08203A),
    hintMark: Color(0xFF1A0E06),
  );

  static const slate = GobanTheme(
    id: 'slate',
    wood: Color(0xFF8C9AA6),
    woodDark: Color(0xFF7A8792),
    line: Color(0xFF2B343C),
    markOnWhite: Color(0xFF1F2933),
    ghostMark: Color(0xFF10243D),
    hintMark: Color(0xFF2B0F04),
  );

  static const all = [kaya, walnut, slate];

  static GobanTheme byId(String? id) =>
      all.firstWhere((t) => t.id == id, orElse: () => kaya);
}

// the boards rebuild when this changes, it is not tied to the app theme
final appGobanTheme = ValueNotifier<GobanTheme>(GobanTheme.kaya);

Future<GobanTheme> gobanThemeSetting(UserRepository user) async =>
    GobanTheme.byId(
        await user.stringSetting(UserRepository.settingGobanTheme));

String gobanThemeName(AppLocalizations l10n, GobanTheme t) => switch (t.id) {
      'walnut' => l10n.gobanWalnut,
      'slate' => l10n.gobanSlate,
      _ => l10n.gobanKaya,
    };
