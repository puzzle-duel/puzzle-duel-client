/// Independent pure Dart CORE-001.v4 Gameplay 2.0 engine (PZD-64).
///
/// Does not mutate legacy `core-001.v1|v2|v3` parsers or golden bytes.
/// Presentation/audio/haptic must not call into scoring from UI callbacks.
library;

export 'src/core001_v4/types.dart';
export 'src/core001_v4/failure.dart';
export 'src/core001_v4/parse.dart';
export 'src/core001_v4/match.dart';
export 'src/core001_v4/effects.dart';
export 'src/core001_v4/shift.dart';
export 'src/core001_v4/placement.dart';
export 'src/core001_v4/resolution.dart';
export 'src/core001_v4/bonus.dart';
export 'src/core001_v4/generator_v2.dart';
export 'src/core001_v4/opportunity_engine.dart';
export 'src/core001_v4/replay.dart';
export 'src/core001_v4/canonical.dart';
export 'src/core001_v4/uat_scenarios.dart';
export 'src/core001_v4/presentation_frames.dart';
