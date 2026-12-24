import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Local preview of the production cloud renderer.
///
/// Run from `apps/mobile`:
/// `flutter run -t lib/presentation/startup/celestial_cloud_preview.dart`
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CelestialCloudPreviewApp());
}

final class CelestialCloudPreviewApp extends StatelessWidget {
  const CelestialCloudPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Celestial cloud preview',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GameTokens.bgDeep,
      ),
      home: const CelestialCloudPreviewScreen(),
    );
  }
}

final class CelestialCloudPreviewScreen extends StatefulWidget {
  const CelestialCloudPreviewScreen({super.key});

  @override
  State<CelestialCloudPreviewScreen> createState() =>
      _CelestialCloudPreviewScreenState();
}

final class _CelestialCloudPreviewScreenState
    extends State<CelestialCloudPreviewScreen> {
  static const _frames = <double>[0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0];

  var _reduceMotion = false;
  var _slowNetwork = false;
  var _slowMotion = false;
  var _playing = false;
  double? _frozen;
  String _status = 'Hazır';

  @override
  void initState() {
    super.initState();
    CelestialFusionSplashGate.instance.restart();
    HomePresentationGate.instance.restart();
    CelestialStartupController.instance.restart();
    CelestialStartupController.instance.addListener(_onStartup);
    unawaited(CelestialCloudTextures.instance.ensureLoaded());
  }

  @override
  void dispose() {
    CelestialStartupController.instance.removeListener(_onStartup);
    super.dispose();
  }

  void _onStartup() {
    if (mounted) setState(() {});
  }

  Future<void> _replay() async {
    if (_playing) return;
    setState(() {
      _playing = true;
      _frozen = null;
      _status = 'Splash';
    });
    CelestialFusionSplashGate.instance.restart();
    HomePresentationGate.instance.restart();
    CelestialStartupController.instance.restart();
    CelestialCloudTextures.instance.restart();
    await CelestialCloudTextures.instance.ensureLoaded();
    if (!mounted) return;
    setState(() {});

    final network = Future<void>.delayed(
      Duration(milliseconds: _slowNetwork ? 4200 : 200),
    );
    await Future<void>.delayed(CelestialFusionSplash.minimumDisplay);
    if (!mounted) return;
    setState(() => _status = 'Bulutlar kapanıyor');
    await CelestialStartupController.instance.closeClouds(
      reduceMotion: _reduceMotion,
    );
    if (!mounted) return;
    setState(() => _status = 'Kapalı bekleme');
    HomePresentationGate.instance.prepare();
    CelestialStartupController.instance.mountHome(const _PreviewHome());
    if (_slowNetwork) {
      await network;
    } else {
      unawaited(network);
    }
    await Future<void>.delayed(const Duration(milliseconds: 280));
    HomePresentationGate.instance.markReady();
    await HomePresentationGate.instance.waitUntilReady();
    if (!mounted) return;
    setState(() => _status = 'Bulutlar açılıyor');
    await CelestialStartupController.instance.openClouds();
    if (!mounted) return;
    setState(() {
      _playing = false;
      _status = 'Home';
    });
  }

  Future<void> _showFrame(int index) async {
    await CelestialCloudTextures.instance.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _frozen = _frames[index];
      _playing = false;
      _status = 'Kare ${_frames[index].toStringAsFixed(2)}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final startup = CelestialStartupController.instance;
    final underlay = startup.home ?? const CelestialFusionSplash();
    final frozen = _frozen;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          underlay,
          if (frozen != null)
            CelestialCloudFlow(
              closing: true,
              reduceMotion: _reduceMotion,
              progress: frozen,
            )
          else if (startup.cloudsVisible)
            CelestialCloudFlow(
              key: const Key('celestial-cloud-flow-host'),
              closing: startup.closing,
              reduceMotion: _reduceMotion,
              playbackScale: _slowMotion ? 4 : 1,
              onCovered: startup.markCovered,
              onRevealed: startup.markRevealed,
            ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: ColoredBox(
                color: const Color(0xCC070B14),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _status,
                        style: const TextStyle(color: GameTokens.textPrimary),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilterChip(
                            label: const Text('Yavaş ağ'),
                            selected: _slowNetwork,
                            onSelected: (value) =>
                                setState(() => _slowNetwork = value),
                          ),
                          FilterChip(
                            label: const Text('Reduced Motion'),
                            selected: _reduceMotion,
                            onSelected: (value) =>
                                setState(() => _reduceMotion = value),
                          ),
                          FilterChip(
                            label: const Text('Slow motion'),
                            selected: _slowMotion,
                            onSelected: (value) =>
                                setState(() => _slowMotion = value),
                          ),
                          FilledButton(
                            onPressed: _playing ? null : _replay,
                            child: const Text('Replay'),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (var i = 0; i < _frames.length; i++)
                            OutlinedButton(
                              onPressed: () => _showFrame(i),
                              child: Text(_frames[i].toStringAsFixed(2)),
                            ),
                        ],
                      ),
                      if (_slowMotion)
                        const Text(
                          'Slow motion aynı eğriyi 4 kat yavaş oynatır.',
                          style: TextStyle(color: GameTokens.textMuted),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _PreviewHome extends StatelessWidget {
  const _PreviewHome();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF12203A),
      child: Center(
        child: Text(
          'Home',
          style: TextStyle(color: GameTokens.textPrimary, fontSize: 28),
        ),
      ),
    );
  }
}
