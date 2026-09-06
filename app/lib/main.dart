import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'data/katago_network.dart';
import 'data/language_packs.dart';
import 'data/puzzle_repository.dart';
import 'data/user_repository.dart';
import 'domain/language.dart';
import 'domain/theme.dart';
import 'goban/goban_theme.dart';
import 'l10n/app_localizations.dart';
import 'navigation.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';

// the analysis engine ships as a binary in the apk, its MIT notice has to
// travel with it and the flutter licence page only knows dart packages
const _katagoLicence = '''
Copyright 2025 David J Wu ("lightvector") and/or other authors of the content
in the KataGo repository.

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
''';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(
    () => Stream.value(
      const LicenseEntryWithLineBreaks([
        'KataGo (analysis engine)',
      ], _katagoLicence),
    ),
  );
  final repo = await PuzzleRepository.openFromAsset();
  final user = await UserRepository.open();
  await _loadPacks(repo);
  final onboarded = await user.rating() != null;
  appLocale.value = localeFor(await languageSetting(user));
  appThemeMode.value = themeModeFor(await themeSetting(user));
  appGobanTheme.value = await gobanThemeSetting(user);
  runApp(MakaGoApp(repo: repo, user: user, onboarded: onboarded));
  if (Platform.isAndroid) _watchOpenedPacks(repo);
}

final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> _loadPacks(PuzzleRepository repo) async {
  final dir = await getApplicationDocumentsDirectory();
  for (final entry in scanPacks(dir).entries) {
    final packDb = await databaseFactory.openDatabase(
      entry.value,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    repo.addPack(entry.key, packDb);
  }
}

// "Open with MakaGO", MainActivity hands the file bytes over this channel
Future<void> _watchOpenedPacks(PuzzleRepository repo) async {
  const channel = MethodChannel('makago/pack');
  channel.setMethodCallHandler((call) async {
    if (call.method == 'packOpened' && call.arguments is Uint8List) {
      await _installPack(repo, call.arguments as Uint8List);
    }
  });
  try {
    final bytes = await channel.invokeMethod<Uint8List>('takePendingPack');
    if (bytes != null) await _installPack(repo, bytes);
  } on MissingPluginException {
    return;
  }
}

Future<void> _installPack(PuzzleRepository repo, Uint8List bytes) async {
  String Function(AppLocalizations) message;
  try {
    final dir = await getApplicationDocumentsDirectory();
    final lang = await importPackBytes(databaseFactory, dir, bytes);
    await repo.removePack(lang);
    final packDb = await databaseFactory.openDatabase(
      '${dir.path}/${packFileName(lang)}',
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
    repo.addPack(lang, packDb);
    message = (l10n) => l10n.packImported(languageNames[lang] ?? lang);
  } on FormatException {
    // not a language pack, maybe a katago network, told apart by its sha-256
    try {
      final dir = await getApplicationDocumentsDirectory();
      final net = await importNetworkBytes(dir, bytes);
      message = (l10n) => l10n.networkInstalled(net.label);
    } on FormatException {
      message = (l10n) => l10n.notAPack;
    } catch (e) {
      message = (l10n) => l10n.importFailed('$e');
    }
  }
  // fetched after the awaits, used at once
  final context = rootMessengerKey.currentContext;
  if (context == null) return;
  // ignore: use_build_context_synchronously
  final l10n = AppLocalizations.of(context)!;
  rootMessengerKey.currentState?.showSnackBar(
    SnackBar(content: Text(message(l10n))),
  );
}

class MakaGoApp extends StatelessWidget {
  final PuzzleRepository repo;
  final UserRepository user;
  final bool onboarded;

  const MakaGoApp({
    super.key,
    required this.repo,
    required this.user,
    required this.onboarded,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLocale, appThemeMode]),
      builder: (context, _) => MaterialApp(
        title: 'MakaGO',
        navigatorObservers: [routeObserver],
        scaffoldMessengerKey: rootMessengerKey,
        locale: appLocale.value,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFDCB35C)),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFDCB35C),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        themeMode: appThemeMode.value,
        home: onboarded
            ? HomeScreen(repo: repo, user: user)
            : OnboardingScreen(repo: repo, user: user),
      ),
    );
  }
}
