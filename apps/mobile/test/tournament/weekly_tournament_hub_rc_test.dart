import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_calendar.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';

WeeklyTournamentOverview _week({required bool accountScoped}) {
  return WeeklyTournamentOverview.tryParse({
    'weekStartUtc': '2026-11-23',
    'weekEndUtc': '2026-11-29',
    'serverNowMs': 1,
    'currentTournamentDate': '2026-11-28',
    'completedDayCount': accountScoped ? 4 : 0,
    'playablePastDayCount': accountScoped ? 2 : 0,
    'accountScoped': accountScoped,
    'days': [
      for (final entry in [
        ('2026-11-23', 'AVAILABLE_PAST', false),
        ('2026-11-24', 'AVAILABLE_PAST', false),
        ('2026-11-25', 'COMPLETED', false),
        ('2026-11-26', 'COMPLETED', false),
        ('2026-11-27', 'COMPLETED', false),
        ('2026-11-28', 'AVAILABLE_TODAY', true),
        ('2026-11-29', 'LOCKED_FUTURE', false),
      ])
        {
          'date': entry.$1,
          'status': entry.$2,
          'isToday': entry.$3,
          'canStart': accountScoped &&
              (entry.$2 == 'AVAILABLE_PAST' || entry.$2 == 'AVAILABLE_TODAY'),
          'canResume': false,
          'canViewResults': accountScoped && entry.$2 == 'COMPLETED',
          'completedBoardCount': entry.$2 == 'COMPLETED' ? 6 : 0,
          'totalBoardCount': 6,
          if (entry.$2 == 'COMPLETED') 'verifiedScore': 1000,
        },
    ],
  })!;
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: TournamentLocale(
      locale: const Locale('tr'),
      child: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(size: Size(320, 700)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('selection is exclusive and keeps calendar geometry stable', (
    tester,
  ) async {
    final overview = _week(accountScoped: true);
    const dates = [
      '2026-11-23',
      '2026-11-24',
      '2026-11-25',
      '2026-11-26',
      '2026-11-27',
      '2026-11-28',
      '2026-11-29',
    ];
    var selected = dates[5];
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) => WeeklyTournamentCalendar(
            overview: overview,
            selectedDate: selected,
            accountScoped: true,
            onSelect: (date) => setState(() => selected = date),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final calendar = find.byKey(const Key('weekly-tournament-calendar'));
    Finder card(String date) => find.byKey(Key('week-day-$date'));
    final initialSize = tester.getSize(calendar);
    final initialRects = {
      for (final date in dates) date: tester.getRect(card(date)),
    };

    for (final date in [dates[2], dates[4], dates[5], dates[0]]) {
      await tester.tap(card(date));
      await tester.pumpAndSettle();
      expect(selected, date);
      expect(tester.getSize(calendar).height, closeTo(initialSize.height, 0.01));
      for (final candidate in dates) {
        final rect = tester.getRect(card(candidate));
        final initial = initialRects[candidate]!;
        expect(rect.top, closeTo(initial.top, 0.01));
        expect(rect.height, closeTo(initial.height, 0.01));
        expect(rect.width, closeTo(initial.width, 0.01));
        final ink = tester.widget<Ink>(
          find.descendant(of: card(candidate), matching: find.byType(Ink)),
        );
        final border = (ink.decoration! as BoxDecoration).border! as Border;
        expect(border.top.width, candidate == date ? 2 : 1.2);
        if (candidate == date) {
          expect(border.top.color, GameTokens.accent);
        }
      }
    }
  });

  testWidgets('RC-03 guest past days stay neutral; today cyan; future locked', (
    tester,
  ) async {
    final overview = _week(accountScoped: false);
    await tester.pumpWidget(
      _wrap(
        WeeklyTournamentCalendar(
          overview: overview,
          selectedDate: '2026-11-28',
          accountScoped: false,
          onSelect: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Pzt 23'), findsOneWidget);
    expect(find.textContaining('Cmt 28'), findsOneWidget);
    expect(find.textContaining('Paz 29'), findsOneWidget);
    // Guest must not show amber catch-up "Oyna" on past days.
    expect(find.text('Oyna'), findsNothing);
    expect(find.text('Tamamlandı'), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_filled_rounded), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsWidgets);

    final pastInk = tester.widget<Ink>(
      find
          .descendant(
            of: find.byKey(const Key('week-day-2026-11-23')),
            matching: find.byType(Ink),
          )
          .first,
    );
    final pastBorder = (pastInk.decoration! as BoxDecoration).border!;
    expect(
      (pastBorder as Border).top.color,
      isNot(GameTokens.scoreGlow),
    );
  });

  testWidgets('RC-03 verified past available is amber and shows day numbers', (
    tester,
  ) async {
    final overview = _week(accountScoped: true);
    await tester.pumpWidget(
      _wrap(
        WeeklyTournamentCalendar(
          overview: overview,
          // Keep selection on today so past-day border shows status color.
          selectedDate: '2026-11-28',
          accountScoped: true,
          onSelect: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Pzt 23'), findsOneWidget);
    expect(find.text('Oyna'), findsWidgets);
    expect(find.text('Tamamlandı'), findsWidgets);

    final pastInk = tester.widget<Ink>(
      find
          .descendant(
            of: find.byKey(const Key('week-day-2026-11-23')),
            matching: find.byType(Ink),
          )
          .first,
    );
    final pastBorder = ((pastInk.decoration! as BoxDecoration).border! as Border)
        .top
        .color;
    expect(pastBorder, GameTokens.scoreGlow);
  });

  testWidgets('RC-03 320px calendar has no overflow', (tester) async {
    final overview = _week(accountScoped: true);
    await tester.pumpWidget(
      _wrap(
        WeeklyTournamentCalendar(
          overview: overview,
          selectedDate: '2026-11-28',
          accountScoped: true,
          onSelect: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
