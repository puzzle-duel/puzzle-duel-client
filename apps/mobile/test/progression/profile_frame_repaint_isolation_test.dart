import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Production [ProfileFrame] / [ProfileFramePainter] isolation — not a substitute painter.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(ProfileFramePainter.resetDebugPaintCount);

  testWidgets(
    'unrelated parent repaint does not re-paint production ProfileFrame',
    (tester) async {
      var tick = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Column(
                  children: [
                    Text('parent-$tick', key: const Key('parent-label')),
                    TextButton(
                      key: const Key('parent-repaint'),
                      onPressed: () => setState(() => tick += 1),
                      child: const Text('repaint parent'),
                    ),
                    const Expanded(
                      child: ColoredBox(
                        color: GameTokens.bgDeep,
                        child: Center(
                          child: ProfileFrame(
                            photoUrl: null,
                            semanticLabel: 'repaint',
                            frameTier: ProfileFrameTier.gold,
                            layout: ProfileFrameLayout.profile,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      final afterFirst = ProfileFramePainter.debugPaintCount;
      expect(afterFirst, greaterThan(0));

      await tester.tap(find.byKey(const Key('parent-repaint')));
      await tester.pump();
      await tester.pump();
      expect(find.text('parent-1'), findsOneWidget);
      expect(
        ProfileFramePainter.debugPaintCount,
        afterFirst,
        reason: 'parent label change must not repaint unchanged ProfileFramePainter',
      );
    },
  );

  testWidgets(
    'leaderboard-style scroll does not keep repainting stable compact frames',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView.builder(
              itemCount: 40,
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
      await tester.pumpAndSettle();
      final afterLayout = ProfileFramePainter.debugPaintCount;
      expect(afterLayout, greaterThan(0));

      await tester.drag(find.byType(ListView), const Offset(0, -320));
      await tester.pumpAndSettle();
      final afterScroll = ProfileFramePainter.debugPaintCount;

      // New rows may paint once when entering the viewport; unbounded
      // continuous repaint of already-built frames is the failure mode.
      expect(afterScroll, greaterThanOrEqualTo(afterLayout));
      expect(
        afterScroll - afterLayout,
        lessThan(afterLayout),
        reason: 'scroll should not re-paint the whole prior viewport unboundedly',
      );

      // Idle pump with no scroll/input must not add paints.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(ProfileFramePainter.debugPaintCount, afterScroll);
    },
  );

  test('ProfileFramePainter shouldRepaint only on meaningful deltas', () {
    final a = ProfileFramePainter(
      tier: ProfileFrameTier.mythic,
      reduceMotion: false,
      photoRadius: 52,
    );
    final same = ProfileFramePainter(
      tier: ProfileFrameTier.mythic,
      reduceMotion: false,
      photoRadius: 52,
    );
    final tierChanged = ProfileFramePainter(
      tier: ProfileFrameTier.immortal,
      reduceMotion: false,
      photoRadius: 52,
    );
    expect(a.shouldRepaint(same), isFalse);
    expect(a.shouldRepaint(tierChanged), isTrue);
  });
}
