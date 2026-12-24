import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

void main() {
  test('rail clip keeps the side bands and drops the horizontal rectangle', () {
    const clipper = VerticalLeagueRailClipper();
    const size = Size(400, 400);
    final path = clipper.getClip(size);
    expect(path.contains(const Offset(8, 200)), isTrue);
    expect(path.contains(const Offset(392, 200)), isTrue);
    expect(path.contains(const Offset(200, 8)), isFalse);
    expect(path.contains(const Offset(200, 392)), isFalse);
    expect(path.contains(const Offset(200, 200)), isFalse);
    expect(path.contains(const Offset(8, 4)), isFalse);
    expect(path.contains(const Offset(392, 396)), isFalse);
  });

  testWidgets('every league frame uses the same vertical rail clip', (
    tester,
  ) async {
    for (final tier in ProfileFrameTier.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 320,
            height: 320,
            child: GameBoardLevelFrame(tier: tier),
          ),
        ),
      );
      final clip = tester.widget<ClipPath>(find.byType(ClipPath));
      expect(clip.clipper, isA<VerticalLeagueRailClipper>());
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        GameBoardLevelFrameCatalog.assetPath(tier),
      );
      expect(find.byType(IgnorePointer), findsWidgets);
    }
  });
}
