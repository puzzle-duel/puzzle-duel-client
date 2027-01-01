/// Immutable Puzzle Duel state, validation, placement, match, shift, move
/// resolution, and accepted `gen-001.v1` challenge generation.
///
/// [applyMove] resolves a complete CORE-001 turn. [generateChallenge] builds a
/// deterministic initial [GeneratedChallenge] under `core-001.v2`.
/// Version `core-001.v3` adds tagged offers, natural no-legal-move terminals,
/// and canonical state hashing (ADR-E01).
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'src/geometric_match.dart';

part 'src/canonical.dart';
part 'src/celestial_flow_transport.dart';
part 'src/celestial_practice.dart';
part 'src/celestial_ranked_wire.dart';
part 'src/challenge_generator.dart';
part 'src/checked_int.dart';
part 'src/deterministic_rng.dart';
part 'src/dfd_math.dart';
part 'src/failure.dart';
part 'src/geometric_adapter.dart';
part 'src/match_shift.dart';
part 'src/parse.dart';
part 'src/placement.dart';
part 'src/practice_adaptive_supply.dart';
part 'src/practice_combo_generator.dart';
part 'src/practice_dynamic_fun_director.dart';
part 'src/resolution.dart';
part 'src/tournament_dynamic_fun.dart';
part 'src/values.dart';
part 'src/wombo/wombo_config.dart';
part 'src/wombo/wombo_match.dart';
part 'src/wombo/wombo_score.dart';
part 'src/wombo/wombo_resolution.dart';
part 'src/wombo/wombo_dispatch.dart';
part 'src/wombo/wombo_playable_config.dart';
part 'src/wombo/wombo_generator.dart';
part 'src/wombo/wombo_session.dart';
part 'src/wombo/wombo_celestial_flow.dart';
part 'src/wombo/wombo_proof_protocol.dart';

