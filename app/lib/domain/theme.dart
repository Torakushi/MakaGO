import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Brightness, Color, Colors, ThemeMode;

import '../data/user_repository.dart';

const themeSystem = 'system';

// the whole app rebuilds when this changes
final appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

ThemeMode themeModeFor(String setting) => switch (setting) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

Future<String> themeSetting(UserRepository user) async =>
    await user.stringSetting(UserRepository.settingThemeMode) ?? themeSystem;

// no single shade clears the contrast bar on both card colours: the
// success and failure colours depend on the theme
Color solvedColor(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFF2E7D32)
    : Colors.green;

Color failedColor(Brightness brightness) => brightness == Brightness.light
    ? const Color(0xFFC62828)
    : Colors.red;
