import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

void main() {
  testWidgets('multi-digit level chips stay single-line and bounded',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: GameTokens.surface,
          body: Wrap(
            children: [
              ProfileLevelChip(level: 1),
              ProfileLevelChip(level: 99),
              ProfileLevelChip(level: 999),
              ProfileLevelChip(level: 9999),
              ProfileLevelChip(level: 10000),
              ProfileLevelChip(level: 100000),
            ],
          ),
        ),
      ),
    );

    for (final label in ['1', '99', '999', '9999', '10000', '100000']) {
      final text = find.byKey(Key('profile-level-chip-$label'));
      expect(text, findsOneWidget);
      final chip = find.ancestor(
        of: text,
        matching: find.byType(ProfileLevelChip),
      );
      expect(chip, findsOneWidget);
      final size = tester.getSize(chip);
      expect(size.height, lessThan(40));
      expect(size.width, lessThanOrEqualTo(96));
    }
  });
}
