import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;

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
