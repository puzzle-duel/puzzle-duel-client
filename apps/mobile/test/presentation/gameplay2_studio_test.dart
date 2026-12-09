import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_screen.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('studio session generates COE board at UAT occupancy', () {
    final session = Gameplay2StudioSession();
    addTearDown(session.dispose);
    expect(session.loadError, isNull);
    expect(session.state, isNotNull);
    expect(session.metrics.targetOccupied, 16);
    expect(session.metrics.occupied, session.metrics.targetOccupied);
  });

  test('hand scenario board loads without COE', () {
    final session = Gameplay2StudioSession();
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.specialWild);
    expect(session.state, isNotNull);
    expect(session.state!.boardSize, 5);
  });

  Future<void> pumpStudio(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: const TournamentLocale(
          locale: Locale('en'),
          child: Gameplay2StudioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  testWidgets('Gameplay2 Studio smoke: scaffold, metrics, staging chrome',
      (tester) async {
    await pumpStudio(tester);

    expect(find.byKey(const Key('gameplay2-studio-scaffold')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-metrics-tile')), findsOneWidget);
    expect(find.byKey(const Key('settings-gameplay2-studio')), findsNothing);
    expect(find.byKey(const Key('gameplay2-regenerate')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-diff-easy')), findsOneWidget);
    // Previews sit below metrics; scroll so ListView builds them.
    await tester.drag(
      find.byKey(const Key('gameplay2-studio-scaffold')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gameplay2-preview-wild')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-bomb')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-lightning')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-multiplier')), findsOneWidget);
  });
}