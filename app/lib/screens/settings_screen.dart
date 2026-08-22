import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/language_packs.dart';
import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../domain/rating.dart';
import '../domain/theme.dart';
import '../goban/goban_theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/level_labels.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  final UserRepository user;
  final PuzzleRepository repo;

  const SettingsScreen({super.key, required this.user, required this.repo});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _autoNext;
  bool? _tapDirect;
  bool? _spacedRepetition;
  bool? _showMascot;
  bool? _hideNotes;
  String? _language;
  String? _puzzleLanguage;
  String? _themeMode;
  String? _gobanTheme;
  Set<String> _translationLanguages = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final autoNext = await widget.user.boolSetting(
      UserRepository.settingAutoNext,
      fallback: false,
    );
    final tapDirect = await widget.user.boolSetting(
      UserRepository.settingTapDirect,
      fallback: false,
    );
    final spaced = await widget.user.boolSetting(
      UserRepository.settingSpacedRepetition,
      fallback: true,
    );
    final mascot = await widget.user.boolSetting(
      UserRepository.settingShowMascot,
      fallback: true,
    );
    final hideNotes = await widget.user.boolSetting(
      UserRepository.settingHideNotes,
      fallback: false,
    );
    final language =
        await widget.user.stringSetting(UserRepository.settingLanguage) ??
        languageSystem;
    final puzzleLanguage =
        await widget.user.stringSetting(UserRepository.settingPuzzleLanguage) ??
        puzzleLanguageApp;
    final theme = await themeSetting(widget.user);
    final goban = (await gobanThemeSetting(widget.user)).id;
    final translationLanguages = await widget.repo.translationLanguages();
    if (!mounted) return;
    setState(() {
      _autoNext = autoNext;
      _tapDirect = tapDirect;
      _spacedRepetition = spaced;
      _showMascot = mascot;
      _hideNotes = hideNotes;
      _language = language;
      _puzzleLanguage = puzzleLanguage;
      _themeMode = theme;
      _gobanTheme = goban;
      _translationLanguages = translationLanguages;
    });
  }

  Future<void> _set(String key, bool value) async {
    await widget.user.setBoolSetting(key, value);
    _load();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // android has no save dialog: the file goes out through the share sheet
  // these two throw data away for good, they do not get the same button
  // as "play again"
  ButtonStyle _dangerStyle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton.styleFrom(
      backgroundColor: scheme.error,
      foregroundColor: scheme.onError,
    );
  }

  // the android save dialog, the same one the import reads from. sharing sent
  // the file to whatever app claimed it, with no way to pick a folder
  Future<void> _export() async {
    final l10n = AppLocalizations.of(context)!;
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final name = 'makago-backup-$stamp.db';
    try {
      final bytes = await widget.user.exportBytes();
      const channel = MethodChannel('makago/pack');
      final saved = await channel.invokeMethod<bool>('saveFile', {
        'name': name,
        'bytes': bytes,
      });
      if (saved != true) return;
      _toast(l10n.backupSaved);
    } catch (e) {
      _toast(l10n.exportFailed('$e'));
    }
  }

  Future<void> _confirmImport() async {
    final l10n = AppLocalizations.of(context)!;
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'MakaGO backup', extensions: ['db']),
      ],
    );
    if (file == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.importBackupTitle),
        content: Text(l10n.importBackupBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: _dangerStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.importAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.user.importBytes(await file.readAsBytes());
      _toast(l10n.backupImported);
      _load();
    } on FormatException {
      _toast(l10n.notABackup);
    } catch (e) {
      _toast(l10n.importFailed('$e'));
    }
  }

  Future<void> _importPack() async {
    final l10n = AppLocalizations.of(context)!;
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'MakaGO language pack',
          extensions: ['db', 'gz'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final lang = await importPackBytes(
        databaseFactory,
        dir,
        await file.readAsBytes(),
      );
      await widget.repo.removePack(lang);
      final packDb = await databaseFactory.openDatabase(
        '${dir.path}/${packFileName(lang)}',
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      widget.repo.addPack(lang, packDb);
      _toast(l10n.packImported(languageNames[lang] ?? lang));
      _load();
    } on FormatException {
      _toast(l10n.notAPack);
    } catch (e) {
      _toast(l10n.importFailed('$e'));
    }
  }

  Future<void> _removePack(String lang) async {
    await widget.repo.removePack(lang);
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${packFileName(lang)}');
    if (file.existsSync()) await file.delete();
    if (!mounted) return;
    _toast(AppLocalizations.of(context)!.packRemoved);
    _load();
  }

  Future<void> _confirmResetStats() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetStatsTitle),
        content: Text(l10n.resetStatsBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: _dangerStyle(context),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.reset),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.user.resetStats();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(l10n.howStrong),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final level in StartLevel.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: FilledButton.tonal(
                  onPressed: () async {
                    await widget.user.setRating(level.rank.toDouble());
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Text(level.label(l10n)),
                ),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.statsResetDone)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final loaded =
        _autoNext != null &&
        _tapDirect != null &&
        _spacedRepetition != null &&
        _showMascot != null &&
        _language != null &&
        _puzzleLanguage != null &&
        _themeMode != null &&
        _gobanTheme != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                SwitchListTile(
                  title: Text(l10n.autoNext),
                  subtitle: Text(l10n.autoNextHint),
                  value: _autoNext!,
                  onChanged: (v) => _set(UserRepository.settingAutoNext, v),
                ),
                SwitchListTile(
                  title: Text(l10n.tapDirect),
                  subtitle: Text(l10n.tapDirectHint),
                  value: _tapDirect!,
                  onChanged: (v) => _set(UserRepository.settingTapDirect, v),
                ),
                SwitchListTile(
                  title: Text(l10n.spacedRepetition),
                  subtitle: Text(l10n.spacedRepetitionHint),
                  value: _spacedRepetition!,
                  onChanged: (v) =>
                      _set(UserRepository.settingSpacedRepetition, v),
                ),
                SwitchListTile(
                  title: Text(l10n.showMaka),
                  subtitle: Text(l10n.showMakaHint),
                  value: _showMascot!,
                  onChanged: (v) => _set(UserRepository.settingShowMascot, v),
                ),
                SwitchListTile(
                  title: Text(l10n.hideNotes),
                  subtitle: Text(l10n.hideNotesHint),
                  value: _hideNotes!,
                  onChanged: (v) => _set(UserRepository.settingHideNotes, v),
                ),
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: Text(l10n.language),
                  subtitle: Text(l10n.languageHint),
                  trailing: DropdownButton<String>(
                    value: _language,
                    items: [
                      DropdownMenuItem(
                        value: languageSystem,
                        child: Text(l10n.systemLanguage),
                      ),
                      for (final entry in languageNames.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await widget.user.setStringSetting(
                        UserRepository.settingLanguage,
                        v,
                      );
                      appLocale.value = localeFor(v);
                      _load();
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.subject),
                  title: Text(l10n.puzzleTexts),
                  subtitle: Text(l10n.puzzleTextsHint),
                  trailing: DropdownButton<String>(
                    value: _puzzleLanguage,
                    items: [
                      DropdownMenuItem(
                        value: puzzleLanguageApp,
                        child: Text(l10n.sameAsApp),
                      ),
                      DropdownMenuItem(
                        value: puzzleLanguageOriginal,
                        child: Text(l10n.originalTexts),
                      ),
                      for (final code in {
                        ...languageNames.keys,
                        ..._translationLanguages,
                      })
                        DropdownMenuItem(
                          value: code,
                          child: Text(languageNames[code] ?? code),
                        ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await widget.user.setStringSetting(
                        UserRepository.settingPuzzleLanguage,
                        v,
                      );
                      _load();
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.brightness_6),
                  title: Text(l10n.theme),
                  subtitle: Text(l10n.themeHint),
                  trailing: DropdownButton<String>(
                    value: _themeMode,
                    items: [
                      DropdownMenuItem(
                        value: themeSystem,
                        child: Text(l10n.themeSystem),
                      ),
                      DropdownMenuItem(
                        value: 'light',
                        child: Text(l10n.themeLight),
                      ),
                      DropdownMenuItem(
                        value: 'dark',
                        child: Text(l10n.themeDark),
                      ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await widget.user.setStringSetting(
                        UserRepository.settingThemeMode,
                        v,
                      );
                      appThemeMode.value = themeModeFor(v);
                      _load();
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.grid_on),
                  title: Text(l10n.gobanTheme),
                  subtitle: Text(l10n.gobanThemeHint),
                  trailing: DropdownButton<String>(
                    value: _gobanTheme,
                    items: [
                      for (final t in GobanTheme.all)
                        DropdownMenuItem(
                          value: t.id,
                          child: Text(gobanThemeName(l10n, t)),
                        ),
                    ],
                    onChanged: (v) async {
                      if (v == null) return;
                      await widget.user.setStringSetting(
                        UserRepository.settingGobanTheme,
                        v,
                      );
                      appGobanTheme.value = GobanTheme.byId(v);
                      _load();
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(l10n.importPack),
                  subtitle: Text(l10n.importPackHint),
                  onTap: _importPack,
                ),
                ListTile(
                  leading: const Icon(Icons.open_in_browser),
                  title: Text(l10n.getMoreLanguages),
                  subtitle: Text(l10n.getMoreLanguagesHint),
                  onTap: () => launchUrl(
                    Uri.parse('https://github.com/Torakushi/MakaGO/releases'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                for (final lang in widget.repo.packLanguages)
                  ListTile(
                    leading: const Icon(Icons.translate_outlined),
                    title: Text(languageNames[lang] ?? lang),
                    subtitle: Text(l10n.languagePack),
                    trailing: IconButton(
                      tooltip: l10n.removeAction,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _removePack(lang),
                    ),
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.upload_outlined),
                  title: Text(l10n.exportProgress),
                  subtitle: Text(l10n.exportProgressHint),
                  onTap: _export,
                ),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: Text(l10n.importProgress),
                  subtitle: Text(l10n.importProgressHint),
                  onTap: _confirmImport,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(l10n.about),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(l10n.resetStats),
                  subtitle: Text(l10n.resetStatsHint),
                  onTap: _confirmResetStats,
                ),
              ],
            ),
    );
  }
}
