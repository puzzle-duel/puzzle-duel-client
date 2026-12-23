import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/main.dart' as application;
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';

void main() {
  setUp(CelestialFusionSplashGate.instance.reset);

  testWidgets('cold launch shows celestial fusion splash before networking', (
    tester,
  ) async {
    await tester.pumpWidget(const application.StagingStartupLoadingScreen());
    await tester.pump();
    expect(find.byKey(const Key('celestial-fusion-splash')), findsOneWidget);
    expect(find.text('Connecting to tournament…'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Offline practice'), findsNothing);
    expect(find.text('Easy'), findsNothing);
    expect(find.text('Medium'), findsNothing);
    expect(find.text('Hard'), findsNothing);
  });

  testWidgets('reduced motion splash is a static brand frame', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: CelestialFusionSplash(reduceMotion: true)),
    );
    await tester.pump();
    expect(find.byKey(const Key('celestial-fusion-logo')), findsOneWidget);
    expect(find.byKey(const Key('celestial-fusion-splash')), findsOneWidget);
  });

  testWidgets(
    'guest auth failure renders explicit error, not legacy practice',
    (tester) async {
      await tester.pumpWidget(
        const application.StagingStartupErrorScreen('AUTH_NETWORK_UNAVAILABLE'),
      );
      expect(find.text('Tournament staging unavailable'), findsOneWidget);
      expect(find.text('AUTH_NETWORK_UNAVAILABLE'), findsOneWidget);
      expect(find.textContaining('Offline practice'), findsNothing);
    },
  );
}
