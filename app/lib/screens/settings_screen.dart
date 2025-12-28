import 'package:flutter/material.dart';

import '../data/user_repository.dart';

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
    if (!mounted) return;
    setState(() {
      _autoNext = autoNext;
      _tapDirect = tapDirect;
      _spacedRepetition = spaced;
    });
  }

  Future<void> _set(String key, bool value) async {
    await widget.user.setBoolSetting(key, value);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final loaded =
        _autoNext != null && _tapDirect != null && _spacedRepetition != null;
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
              ],
            ),
    );
  }
}
