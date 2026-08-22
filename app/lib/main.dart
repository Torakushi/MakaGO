import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
    message = (l10n) => l10n.notAPack;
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
