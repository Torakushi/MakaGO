import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/language.dart';
import '../domain/theme.dart';
import '../goban/goban_theme.dart';
import '../l10n/app_localizations.dart';

// the look settings you want while a board is on screen, nothing that can
// touch progress. The full screen stays in the settings.
Future<void> showDisplaySheet(
  BuildContext context, {
  required UserRepository user,
  PuzzleRepository? repo,
  VoidCallback? onPuzzleLanguageChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => _DisplaySheet(
      user: user,
      repo: repo,
      onPuzzleLanguageChanged: onPuzzleLanguageChanged,
    ),
  );
}

class _DisplaySheet extends StatefulWidget {
  final UserRepository user;
  final PuzzleRepository? repo;
  final VoidCallback? onPuzzleLanguageChanged;

  const _DisplaySheet({
    required this.user,
    this.repo,
    this.onPuzzleLanguageChanged,
  });

  @override
  State<_DisplaySheet> createState() => _DisplaySheetState();
}

class _DisplaySheetState extends State<_DisplaySheet> {
  String? _themeMode;
  String? _puzzleLanguage;
  Set<String> _languages = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final theme = await themeSetting(widget.user);
    final puzzleLanguage =
        await widget.user.stringSetting(UserRepository.settingPuzzleLanguage) ??
        puzzleLanguageApp;
    final languages =
        await widget.repo?.translationLanguages() ?? const <String>{};
    if (!mounted) return;
    setState(() {
      _themeMode = theme;
      _puzzleLanguage = puzzleLanguage;
      _languages = languages;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_themeMode == null || _puzzleLanguage == null) {
      return const SizedBox(height: 180);
    }
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.grid_on),
            title: Text(l10n.gobanTheme),
            trailing: ValueListenableBuilder<GobanTheme>(
              valueListenable: appGobanTheme,
              builder: (context, current, _) => DropdownButton<String>(
                value: current.id,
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
                },
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6),
            title: Text(l10n.theme),
            trailing: DropdownButton<String>(
              value: _themeMode,
              items: [
                DropdownMenuItem(
                  value: themeSystem,
                  child: Text(l10n.themeSystem),
                ),
                DropdownMenuItem(value: 'light', child: Text(l10n.themeLight)),
                DropdownMenuItem(value: 'dark', child: Text(l10n.themeDark)),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await widget.user.setStringSetting(
                  UserRepository.settingThemeMode,
                  v,
                );
                appThemeMode.value = themeModeFor(v);
                setState(() => _themeMode = v);
              },
            ),
          ),
          // no puzzle texts on the free board
          if (widget.repo != null)
            ListTile(
              leading: const Icon(Icons.subject),
              title: Text(l10n.puzzleTexts),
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
                  for (final code in {...languageNames.keys, ..._languages})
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
                  setState(() => _puzzleLanguage = v);
                  widget.onPuzzleLanguageChanged?.call();
                },
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
