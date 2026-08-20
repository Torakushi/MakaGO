import 'dart:math';

import '../data/puzzle_repository.dart';
import '../data/user_repository.dart';
import 'calibration.dart';
import 'quick_play.dart';

// easy, at level, challenge
const dailySlotOffsets = [-3, 0, 3];

enum DailySlotState { pending, solved, failed }

class DailyState {
  final String day;
  final List<int> ids;
  final List<DailySlotState> states;
  final int streak;

  const DailyState({
    required this.day,
    required this.ids,
    required this.states,
    required this.streak,
  });

  bool get allAttempted =>
      states.isNotEmpty && states.every((s) => s != DailySlotState.pending);
}

String dayKey(DateTime now) =>
    '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

class DailyStore {
  final PuzzleRepository puzzles;
  final UserRepository user;

  DailyStore({required this.puzzles, required this.user});

  // today's picks, drawn once then read back from kv all day
  Future<DailyState?> load(
    DateTime now, {
    double? rating,
    Calibration? calibration,
  }) async {
    final today = dayKey(now);
    final storedDay = await user.stringSetting(UserRepository.kvDailyDate);
    if (storedDay == today) {
      final ids = _parseIds(
        await user.stringSetting(UserRepository.kvDailyIds),
      );
      final states = _parseStates(
        await user.stringSetting(UserRepository.kvDailyState),
      );
      if (ids.length == dailySlotOffsets.length &&
          states.length == ids.length) {
        return DailyState(
          day: today,
          ids: ids,
          states: states,
          streak: await _streak(),
        );
      }
    }
    if (rating == null) return null;
    final ids = await _pick(now, rating, calibration);
    if (ids == null) return null;
    final states = List.filled(ids.length, DailySlotState.pending);
    await user.setStringSetting(UserRepository.kvDailyDate, today);
    await user.setStringSetting(UserRepository.kvDailyIds, ids.join(','));
    await _saveStates(states);
    return DailyState(
      day: today,
      ids: ids,
      states: states,
      streak: await _streak(),
    );
  }

  Future<List<int>?> _pick(
    DateTime now,
    double rating,
    Calibration? calibration,
  ) async {
    // seeded on the day, so a lost kv redraws the same three
    final rng = Random(dayKey(now).hashCode);
    final picker = QuickPlayPicker(
      puzzles: puzzles,
      user: user,
      calibration: calibration,
      rng: rng,
    );
    final ids = <int>[];
    for (final offset in dailySlotOffsets) {
      final target = (rating + offset).clamp(0, 38).toDouble();
      final pick = await picker.next(target, excluded: ids.toSet());
      if (pick == null) return null;
      ids.add(pick.id);
    }
    return ids;
  }

  Future<DailyState> record(
    DailyState state,
    int slot,
    DailySlotState result,
    DateTime now,
  ) async {
    final states = List.of(state.states);
    states[slot] = result;
    await _saveStates(states);
    var streak = state.streak;
    final done = DailyState(
      day: state.day,
      ids: state.ids,
      states: states,
      streak: streak,
    );
    if (done.allAttempted) {
      final last = await user.stringSetting(UserRepository.kvDailyLastDone);
      final yesterday = dayKey(now.subtract(const Duration(days: 1)));
      streak = last == yesterday ? streak + 1 : 1;
      await user.setStringSetting(
        UserRepository.kvDailyStreak,
        streak.toString(),
      );
      await user.setStringSetting(UserRepository.kvDailyLastDone, state.day);
    }
    return DailyState(
      day: state.day,
      ids: state.ids,
      states: states,
      streak: streak,
    );
  }

  Future<int> _streak() async {
    final raw = await user.stringSetting(UserRepository.kvDailyStreak);
    return int.tryParse(raw ?? '') ?? 0;
  }

  Future<void> _saveStates(List<DailySlotState> states) =>
      user.setStringSetting(
        UserRepository.kvDailyState,
        states.map((s) => s.name).join(','),
      );

  static List<int> _parseIds(String? raw) =>
      (raw ?? '').split(',').map(int.tryParse).whereType<int>().toList();

  static List<DailySlotState> _parseStates(String? raw) => (raw ?? '')
      .split(',')
      .map(
        (n) => DailySlotState.values.cast<DailySlotState?>().firstWhere(
          (s) => s!.name == n,
          orElse: () => null,
        ),
      )
      .whereType<DailySlotState>()
      .toList();
}
