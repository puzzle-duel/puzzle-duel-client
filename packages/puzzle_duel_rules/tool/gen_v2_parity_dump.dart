/// Dump canonical gen-001.v2 raw challenge bytes for Dart↔TS parity.
library;

import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';

void main(List<String> args) {
  final seeds = args.isEmpty
      ? const [1, 7, 42, 99, 12345]
      : args.map(int.parse).toList();
  for (final profile in V4Difficulty.values) {
    for (final seed in seeds) {
      final raw = generateChallengeV2Raw(profile: profile, seed: seed);
      if (!raw.ok || raw.state == null || raw.specialIndices == null) {
        stdout.writeln(
          jsonEncode({
            'runtime': 'dart',
            'profile': profile.wire,
            'seed': seed,
            'ok': false,
            'error': raw.error,
          }),
        );
        continue;
      }
      stdout.writeln(
        jsonEncode({
          'runtime': 'dart',
          'profile': profile.wire,
          'seed': seed,
          'ok': true,
          'specialIndices': raw.specialIndices,
          'stateHash': stateHashV4(raw.state!),
          'canonical': canonicalJsonV4(raw.state!.toJson()),
        }),
      );
    }
  }
}
