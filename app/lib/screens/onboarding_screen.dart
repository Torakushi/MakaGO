import 'package:flutter/material.dart';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import '../domain/rating.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatelessWidget {
  final PuzzleRepository repo;
  final UserRepository user;

  const OnboardingScreen({super.key, required this.repo, required this.user});

  Future<void> _pick(BuildContext context, StartLevel level) async {
    await user.setRating(level.rank.toDouble());
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
          builder: (_) => HomeScreen(repo: repo, user: user)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Welcome!',
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text('How strong are you at Go?'),
              const SizedBox(height: 24),
              for (final level in StartLevel.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: FilledButton.tonal(
                    onPressed: () => _pick(context, level),
                    child: Text(level.label),
                  ),
                ),
              const SizedBox(height: 16),
              const Text(
                'This only seeds your rating, it will adjust as you play.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
