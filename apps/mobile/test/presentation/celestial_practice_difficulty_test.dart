import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/practice_flow.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  testWidgets('candidate picker shows 7/21, 6/18, 5/15 in Turkish order', (
    tester,
  ) async {
    DifficultyProfile? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeDifficultyPicker(
          copy: const TournamentCopy(Locale('tr')),
          celestialFlow: true,
          onPick: (profile) => selected = profile,
          onClose: () {},
        ),
      ),
    );
    for (final (wire, label, detail, profile) in [
      ('easy', 'Kolay', '7×7 tahta, 21 hamle', DifficultyProfile.hard),
      ('medium', 'Orta', '6×6 tahta, 18 hamle', DifficultyProfile.medium),
      ('hard', 'Zor', '5×5 tahta, 15 hamle', DifficultyProfile.easy),
    ]) {
      final button = find.byKey(Key('practice-$wire'));
      expect(find.descendant(of: button, matching: find.text(label)), findsOneWidget);
      expect(find.descendant(of: button, matching: find.text(detail)), findsOneWidget);
      await tester.ensureVisible(button);
      await tester.tap(button);
      expect(selected, profile);
    }
    expect(tester.takeException(), isNull);
  });
}
