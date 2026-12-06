import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_leaderboard_view.dart';

void main() {
  for (final language in ['tr', 'en']) {
    testWidgets('rank card keeps share slot during refresh ($language)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final copy = TournamentCopy(Locale(language));
      var taps = 0;
      const self = {'rank': 1, 'score': 2700};
      final card = find.byKey(const Key('self-rank'));
      final share = find.byKey(const Key('leaderboard-challenge-share'));
      final following = find.byKey(const Key('following'));

      Future<void> render({Object? row = self, bool waiting = false,
        bool shareable = false}) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  LeaderboardRankCard(
                    copy: copy,
                    self: row,
                    waiting: waiting,
                    onShare: shareable ? () => taps++ : null,
                  ),
                  const SizedBox(key: Key('following'), height: 10),
                ],
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await render(shareable: true);
      final settled = tester.getRect(card);
      final followingY = tester.getTopLeft(following).dy;
      expect(share, findsOneWidget);
      await tester.tap(share);
      expect(taps, 1);

      // Category refresh retains a server self row but disables sharing.
      await render(waiting: true);
      expect(share, findsNothing);
      expect(tester.getRect(card), settled);
      expect(tester.getTopLeft(following).dy, followingY);
      expect(taps, 1);

      await render(shareable: true);
      expect(tester.getRect(card), settled);
      expect(tester.getTopLeft(following).dy, followingY);
      expect(share, findsOneWidget);

      // No self row: never expose an actionable share button or fabricated rank.
      await render(row: null, waiting: true);
      expect(share, findsNothing);
      expect(find.text(copy.boardLoading), findsOneWidget);
      expect(tester.getSize(card).height, greaterThanOrEqualTo(settled.height - 1));
      await render(row: null);
      expect(share, findsNothing);
      expect(find.text(copy.unranked), findsOneWidget);
    });
  }
}
