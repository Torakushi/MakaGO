import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import '../l10n/app_localizations.dart';
import '../l10n/level_labels.dart';
import '../widgets/mascot.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatelessWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const OnboardingScreen({super.key, required this.repo, required this.user});

  Future<void> _pick(BuildContext context, StartLevel level) async {
    await user.setRating(level.rank.toDouble());
    await user.setBoolSetting(UserRepository.kvMakaIntroduced, true);
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
          builder: (_) => HomeScreen(repo: repo, user: user)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MascotAvatar(face: MascotFace.neutral, size: 96),
              const SizedBox(height: 12),
              Text(l10n.welcome,
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(l10n.makaIntro),
              const SizedBox(height: 8),
              Text(l10n.howStrong),
              const SizedBox(height: 24),
              for (final level in StartLevel.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: FilledButton.tonal(
                    onPressed: () => _pick(context, level),
                    child: Text(level.label(l10n)),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                l10n.seedNote,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
