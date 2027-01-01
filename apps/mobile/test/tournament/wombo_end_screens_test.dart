import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_exit_confirmation.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_result_screen.dart';

PrivateProgression progression(int xp) {
  final p = ProgressionMath.snapshotForXp(xp);
  return PrivateProgression(
    level: p.level,
    frameTier: p.frameTier,
    totalXP: p.totalXp,
    xpIntoLevel: p.xpIntoLevel,
    xpRequiredForNextLevel: p.levelCost,
    ruleVersion: ProgressionRule.version,
    revision: 4,
  );
}

void main() {
  testWidgets('only explicit abandon confirms early exit; warning has danger color', (tester) async {
    bool? decision;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          decision = await confirmWomboExit(context, score: 446010, turkish: true);
        },
        child: const Text('Open'),
      ),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Potansiyel kazanım: 45 XP'), findsOneWidget);
    final warning = tester.widget<Text>(find.byKey(const Key('wombo-exit-xp-warning')));
    final span = warning.textSpan! as TextSpan;
    expect((span.children!.last as TextSpan).style!.color, GameTokens.danger);
    expect((span.children!.first as TextSpan).style?.color, isNull);
    await tester.tap(find.byKey(const Key('wombo-exit-continue')));
    await tester.pumpAndSettle();
    expect(decision, false);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wombo-exit-abandon')));
    await tester.pumpAndSettle();
    expect(decision, true);
  });

  testWidgets('pending result never inflates confirmed total; receipt updates actual XP', (tester) async {
    Widget screen(WomboResultXpStatus status, int? delta, int total) => MaterialApp(
      home: Scaffold(body: WomboResultScreen(
        turkish: true, score: 446010, bestWave: 22, bonusMoves: 89,
        xpStatus: status, confirmedXp: delta, profile: progression(total),
        onAgain: () {}, onHome: () {},
      )),
    );
    await tester.pumpWidget(screen(WomboResultXpStatus.pending, null, 100));
    expect(find.text('+45 XP'), findsOneWidget);
    expect(find.text('Sunucu onayı bekleniyor'), findsOneWidget);
    expect(find.text('Toplam 100 XP'), findsOneWidget);
    expect(find.byKey(const Key('wombo-confirmed-xp')), findsNothing);
    await tester.pumpWidget(screen(WomboResultXpStatus.confirmed, 45, 145));
    expect(find.byKey(const Key('wombo-confirmed-xp')), findsOneWidget);
    expect(find.text('Toplam 145 XP'), findsOneWidget);
    expect(find.text('Profiline eklendi'), findsOneWidget);
    // A stale/incorrect fixed-20 reply cannot display verified earnings.
    await tester.pumpWidget(screen(WomboResultXpStatus.confirmed, 20, 145));
    expect(find.byKey(const Key('wombo-confirmed-xp')), findsNothing);
  });
}
