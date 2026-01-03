import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/user_repository.dart';
import '../domain/rating.dart';

class SettingsScreen extends StatefulWidget {
  final UserRepository user;

  const SettingsScreen({super.key, required this.user});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool? _autoNext;
  bool? _tapDirect;
  bool? _spacedRepetition;
  bool? _showMascot;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final autoNext = await widget.user
        .boolSetting(UserRepository.settingAutoNext, fallback: false);
    final tapDirect = await widget.user
        .boolSetting(UserRepository.settingTapDirect, fallback: false);
    final spaced = await widget.user
        .boolSetting(UserRepository.settingSpacedRepetition, fallback: true);
    final mascot = await widget.user
        .boolSetting(UserRepository.settingShowMascot, fallback: true);
    if (!mounted) return;
    setState(() {
      _autoNext = autoNext;
      _tapDirect = tapDirect;
      _spacedRepetition = spaced;
      _showMascot = mascot;
    });
  }

  Future<void> _set(String key, bool value) async {
    await widget.user.setBoolSetting(key, value);
    _load();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export() async {
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final location =
        await getSaveLocation(suggestedName: 'makago-backup-$stamp.db');
    if (location == null) return;
    try {
      final bytes = await widget.user.exportBytes();
      await XFile.fromData(bytes, mimeType: 'application/octet-stream')
          .saveTo(location.path);
      _toast('Backup saved');
    } catch (e) {
      _toast('Export failed: $e');
    }
  }

  Future<void> _confirmImport() async {
    final file = await openFile(acceptedTypeGroups: [
      const XTypeGroup(label: 'MakaGO backup', extensions: ['db'])
    ]);
    if (file == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import backup?'),
        content: const Text(
            'Your current rating, progress and history will be REPLACED by '
            'the backup. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.user.importBytes(await file.readAsBytes());
      _toast('Backup imported');
      _load();
    } on FormatException {
      _toast('This file is not a MakaGO backup');
    } catch (e) {
      _toast('Import failed: $e');
    }
  }

  Future<void> _confirmResetStats() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset statistics?'),
        content: const Text(
            'The whole attempts history and your rating will be deleted, '
            'and you will pick your level again. Solved puzzles are kept. '
            'This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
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
        title: const Text('How strong are you at Go?'),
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
                  child: Text(level.label),
                ),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Statistics reset')));
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _autoNext != null &&
        _tapDirect != null &&
        _spacedRepetition != null &&
        _showMascot != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                SwitchListTile(
                  title: const Text('Auto next in Quick Play'),
                  subtitle: const Text(
                      'Go to the next puzzle without waiting on the result screen'),
                  value: _autoNext!,
                  onChanged: (v) => _set(UserRepository.settingAutoNext, v),
                ),
                SwitchListTile(
                  title: const Text('Direct stone placement'),
                  subtitle: const Text(
                      'One tap plays the stone, no confirmation tap'),
                  value: _tapDirect!,
                  onChanged: (v) => _set(UserRepository.settingTapDirect, v),
                ),
                SwitchListTile(
                  title: const Text('Spaced repetition'),
                  subtitle: const Text(
                      'Solved puzzles come back in Quick Play after a week. '
                      'Off means a solved puzzle never comes back'),
                  value: _spacedRepetition!,
                  onChanged: (v) =>
                      _set(UserRepository.settingSpacedRepetition, v),
                ),
                SwitchListTile(
                  title: const Text('Show Maka'),
                  subtitle: const Text(
                      'The mascot reacts to your results and comments '
                      'the tutorials'),
                  value: _showMascot!,
                  onChanged: (v) => _set(UserRepository.settingShowMascot, v),
                ),
                if (!kIsWeb) ...[
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.upload_outlined),
                    title: const Text('Export progress'),
                    subtitle: const Text(
                        'Saves rating, progress and history to a backup file'),
                    onTap: _export,
                  ),
                  ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: const Text('Import progress'),
                    subtitle: const Text(
                        'Replaces everything with a backup file'),
                    onTap: _confirmImport,
                  ),
                ],
                const Divider(),
                ListTile(
                  leading: Icon(Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error),
                  title: const Text('Reset statistics'),
                  subtitle: const Text(
                      'Clears the attempts history and the rating, then '
                      'asks your level again. Solved puzzles are kept'),
                  onTap: _confirmResetStats,
                ),
              ],
            ),
    );
  }
}
