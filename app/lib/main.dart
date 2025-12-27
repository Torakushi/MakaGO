import 'package:flutter/material.dart';

import 'data/puzzle_repository.dart';
import 'data/user_repository.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await PuzzleRepository.openFromAsset();
  final user = await UserRepository.open();
  final onboarded = await user.rating() != null;
  runApp(MakaGoApp(repo: repo, user: user, onboarded: onboarded));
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
    return MaterialApp(
      title: 'MakaGO',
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
      home: onboarded
          ? HomeScreen(repo: repo, user: user)
          : OnboardingScreen(repo: repo, user: user),
    );
  }
}
