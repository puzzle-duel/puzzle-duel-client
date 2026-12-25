import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

void main() {
  testWidgets('every league frame paints the full approved PNG overlay', (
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
      expect(find.byType(ClipPath), findsNothing);
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        GameBoardLevelFrameCatalog.assetPath(tier),
      );
      expect(image.fit, BoxFit.contain);
      expect(find.byType(IgnorePointer), findsWidgets);
    }
  });
}
