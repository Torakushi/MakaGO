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

  const GobanTheme({
    required this.id,
    required this.wood,
    required this.woodDark,
    required this.line,
    required this.markOnWhite,
  });

  static const kaya = GobanTheme(
    id: 'kaya',
    wood: Color(0xFFDCB35C),
    woodDark: Color(0xFFC89B45),
    line: Color(0xFF5B4423),
    markOnWhite: Color(0xFF7A2E12),
  );

  static const walnut = GobanTheme(
    id: 'walnut',
    wood: Color(0xFF9C6B3F),
    woodDark: Color(0xFF7E5330),
    line: Color(0xFF2E1B0C),
    markOnWhite: Color(0xFF5A1D0A),
  );

  static const slate = GobanTheme(
    id: 'slate',
    wood: Color(0xFF8C9AA6),
    woodDark: Color(0xFF7A8792),
    line: Color(0xFF2B343C),
    markOnWhite: Color(0xFF1F2933),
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
