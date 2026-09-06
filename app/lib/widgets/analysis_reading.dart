import 'package:flutter/material.dart';

import '../engine/katago_client.dart';

// winrate and lead come from black's side, shown in the B+/W+ convention
class AnalysisReading extends StatelessWidget {
  final AnalysisResult? result;

  const AnalysisReading({super.key, this.result});

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    if (result == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 32, vertical: 4),
        child: LinearProgressIndicator(),
      );
    }
    final lead = result.scoreLead;
    final leadText = lead >= 0
        ? 'B+${lead.toStringAsFixed(1)}'
        : 'W+${(-lead).toStringAsFixed(1)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: result.winrate,
              minHeight: 8,
              color: Colors.black,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '⚫ ${(result.winrate * 100).round()}%  ·  $leadText',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
