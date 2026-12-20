import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/theme/app_theme.dart';

void main() {
  testWidgets('loading keeps size, shows indicator, and blocks taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: PuzzleDuelTheme.dark(),
        home: Scaffold(
          body: Center(
            child: PzdLoadingButton(
              key: const Key('loading-action'),
              loading: false,
              onPressed: () => taps++,
              child: const Text('Devam'),
            ),
          ),
        ),
      ),
    );
    final idle = tester.getSize(find.byKey(const Key('loading-action')));
    await tester.tap(find.byKey(const Key('loading-action')));
    expect(taps, 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: PuzzleDuelTheme.dark(),
        home: Scaffold(
          body: Center(
            child: PzdLoadingButton(
              key: const Key('loading-action'),
              loading: true,
              onPressed: () => taps++,
              child: const Text('Devam'),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('loading-action'))), idle);
    await tester.tap(find.byKey(const Key('loading-action')));
    expect(taps, 1);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('reduced motion uses a static indicator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PuzzleDuelTheme.dark(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: PzdLoadingButton(
              loading: true,
              onPressed: () {},
              child: const Text('Devam'),
            ),
          ),
        ),
      ),
    );
    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.value, 0.75);
  });

  testWidgets('error recovery re-enables the button after loading', (
    tester,
  ) async {
    var taps = 0;
    var loading = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: PuzzleDuelTheme.dark(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return PzdLoadingButton(
                key: const Key('loading-action'),
                loading: loading,
                onPressed: () => taps++,
                child: const Text('Devam'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('loading-action')));
    expect(taps, 0);
    loading = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: PuzzleDuelTheme.dark(),
        home: Scaffold(
          body: PzdLoadingButton(
            key: const Key('loading-action'),
            loading: false,
            onPressed: () => taps++,
            child: const Text('Devam'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('loading-action')));
    expect(taps, 1);
  });
}
