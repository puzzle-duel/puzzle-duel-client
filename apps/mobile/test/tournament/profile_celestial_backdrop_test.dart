import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/tournament/profile_celestial_backdrop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shared ArcadeBackdrop paints celestial clouds by default',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: const ArcadeBackdrop(
          child: SizedBox(key: Key('celestial-child'), width: 40, height: 40),
        ),
      ),
    );
    expect(find.byKey(const Key('app-celestial-clouds')), findsOneWidget);
    expect(find.byKey(const Key('celestial-child')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light),
        home: const ArcadeBackdrop(
          child: SizedBox(key: Key('celestial-child-light'), width: 40, height: 40),
        ),
      ),
    );
    expect(find.byKey(const Key('app-celestial-clouds')), findsOneWidget);
    expect(find.byKey(const Key('celestial-child-light')), findsOneWidget);
  });

  testWidgets('gameplay plain shell has no cloud layer', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArcadeBackdrop(
          celestial: false,
          child: SizedBox(key: Key('plain-child'), width: 40, height: 40),
        ),
      ),
    );
    expect(find.byKey(const Key('app-celestial-clouds')), findsNothing);
    expect(find.byKey(const Key('plain-child')), findsOneWidget);
  });

  test('cloud asset path and profile alias share one source', () {
    expect(
      ArcadeBackdrop.cloudAssetPath,
      'assets/branding/celestial_clouds.webp',
    );
    expect(
      ProfileCelestialBackdrop.cloudAssetPath,
      ArcadeBackdrop.cloudAssetPath,
    );
  });
}
