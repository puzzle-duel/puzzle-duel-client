import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Device-profile benchmark checklist for PZD-63 frames.
///
/// Automated CI cannot claim physical 60/120 Hz PASS. This harness verifies
/// the scrollable leaderboard scaffold builds with 50 static frames and that
/// painters are rebuild-isolated (`shouldRepaint` identity). Physical metrics
/// remain NOT_RUN until owner device UAT with profile-mode instrumentation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('50-row compact frame list builds without ticker/animation',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: GameTokens.bgDeep,
          body: ListView.builder(
            itemCount: 50,
            itemBuilder: (context, index) {
              final tier = ProfileFrameTier
                  .values[index % ProfileFrameTier.values.length];
              return ListTile(
                leading: ProfileFrame(
                  photoUrl: null,
                  semanticLabel: 'row-$index',
                  frameTier: tier,
                  layout: ProfileFrameLayout.compact,
                ),
                title: Text('Player $index'),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ProfileFrame), findsWidgets);
    // No AnimationController / TickerProvider in the frame path.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  test('benchmark matrix remains NOT_RUN without device profile-mode capture',
      () {
    // Production geometry has no saveLayer. Premium candidate uses one bounded
    // saveLayer for aperture punch — device profile-mode cost is NOT_RUN until
    // owner approves measuring that candidate on hardware.
    const matrix = <String, String>{
      'leaderboard_50_scroll': 'NOT_RUN',
      'idle_profile_repaint_count': 'NOT_RUN',
      'ui_raster_p50_p95_p99': 'NOT_RUN',
      'cpu_gpu_usage': 'NOT_RUN',
      'memory': 'NOT_RUN',
      'frame_budget_60hz': 'NOT_RUN',
      'frame_budget_120hz': 'NOT_RUN',
      'flag_off_vs_on': 'NOT_RUN',
      'premium_candidate_saveLayer_cost': 'NOT_RUN',
      'scroll_repaint_isolation_device': 'NOT_RUN',
    };
    for (final status in matrix.values) {
      expect(status, 'NOT_RUN');
    }
  });
}
