import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_preview.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

Map<String, Object?> published() => {
  'originalUtcDate': '2026-11-30',
  'all': 2100,
  'games': [
    for (final label in ['E1', 'E2', 'E3', 'M1', 'M2', 'H1'])
      {'label': label, 'score': 350},
  ],
};

TournamentShareData? mapPublished(Map<String, Object?> value, {bool verified = true}) =>
    TournamentShareData.fromPublished(result: value, date: '2026-11-30', verified: verified);

Map<String, Object?> board() => {
  'board': 'weekly', 'period': '2026-11-30', 'category': 'ALL',
  'state': 'PROVISIONAL', 'self': {'rank': 3, 'score': 4820},
};

TournamentShareData? mapBoard(Map<String, Object?> value, {bool verified = true}) =>
    TournamentShareData.fromLeaderboard(
      board: value, weekly: true, expectedCategory: 'ALL',
      expectedPeriod: '2026-11-30', verified: verified,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('share branding is a separate 256px RGBA PNG asset', () async {
    final bytes = await rootBundle.load('assets/branding/share_logo_transparent.png');
    expect(bytes.getUint32(16), 256);
    expect(bytes.getUint32(20), 256);
    expect(bytes.getUint8(24), 8);
    expect(bytes.getUint8(25), 6); // PNG truecolor with alpha.
  });

  test('published result requires six distinct verified subgames and exact total', () {
    final result = mapPublished(published())!;
    expect(result.completed, 6);
    expect(result.score, 2100);
    expect(result.rank, isNull);
    expect(mapPublished({'all': 2100}), isNull);
    expect(mapPublished({...published(), 'all': 2101}), isNull);
    expect(mapPublished({...published(), 'originalUtcDate': '2026-11-29'}), isNull);
    expect(mapPublished(published(), verified: false), isNull);
  });

  test('only authenticated self with matching board period/category is shareable', () {
    final result = mapBoard(board())!;
    expect(result.rank, 3);
    expect(result.isFinal, isFalse);
    expect(mapBoard({...board(), 'state': 'FINAL'})!.isFinal, isTrue);
    expect(mapBoard({...board(), 'self': null, 'rows': [{'rank': 1, 'score': 9999}]}), isNull);
    expect(mapBoard({...board(), 'category': 'EASY'}), isNull);
    expect(mapBoard({...board(), 'period': '2026-11-23'}), isNull);
    expect(mapBoard(board(), verified: false), isNull);
  });

  for (final format in ShareExportFormat.values) {
    for (final language in ['tr', 'en']) {
      testWidgets('artwork ${format.name} $language fits at exact logical size', (tester) async {
        final data = mapBoard(board())!;
        await tester.binding.setSurfaceSize(const Size(1000, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(MaterialApp(
          home: Center(child: SizedBox(
            width: format.width / 3, height: format.height / 3,
            child: ChallengeShareCard(
              copy: TournamentCopy(Locale(language)), format: format, tournament: data,
            ),
          )),
        ));
        await tester.pumpAndSettle();
        expect(find.text(language == 'tr' ? '4.820' : '4,820'), findsOneWidget);
        final logo = tester.widget<Image>(find.byType(Image).first);
        expect(
          (logo.image as AssetImage).assetName,
          'assets/branding/share_logo_transparent.png',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
