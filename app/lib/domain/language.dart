import 'package:flutter/foundation.dart';
import 'dart:ui';

import '../data/user_repository.dart';

// 'system' follows the phone, else a bare code like 'fr', never 'fr_FR'
const languageSystem = 'system';

// adding a language: one ARB file in lib/l10n plus one entry here
const languageNames = {'en': 'English', 'fr': 'Français'};

// the whole app rebuilds when this changes. null follows the phone
final appLocale = ValueNotifier<Locale?>(null);

Locale? localeFor(String setting) =>
    setting == languageSystem ? null : Locale(setting);

Future<String> languageSetting(UserRepository user) async =>
    await user.stringSetting(UserRepository.settingLanguage) ?? languageSystem;

Future<String> effectiveLanguage(UserRepository user) async {
  final setting = await languageSetting(user);
  if (setting != languageSystem) return setting;
  return PlatformDispatcher.instance.locale.languageCode.toLowerCase();
}

// puzzle texts follow the app language unless overridden. 'original' is never
// a stored lang, so translationsFor finds nothing
const puzzleLanguageApp = 'app';
const puzzleLanguageOriginal = 'original';

Future<String> effectivePuzzleLanguage(UserRepository user) async {
  final setting = await user.stringSetting(
    UserRepository.settingPuzzleLanguage,
  );
  if (setting == null || setting == puzzleLanguageApp) {
    return effectiveLanguage(user);
  }
  return setting;
}
