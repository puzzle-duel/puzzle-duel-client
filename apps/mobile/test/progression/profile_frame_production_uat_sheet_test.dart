import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import 'load_material_fonts.dart';

bool get _ciPixelGoldenSkip {
  if (Platform.environment['PZD_FORCE_PROFILE_FRAME_GOLDENS'] == '1') {
    return false;
  }
  return Platform.environment.containsKey('CI') && !Platform.isMacOS;
}

/// Representative levels for each prestige tier (production mapping).
const _tierLevels = <ProfileFrameTier, int>{
  ProfileFrameTier.neutral: 3,
  ProfileFrameTier.bronze: 7,
  ProfileFrameTier.silver: 15,
  ProfileFrameTier.gold: 28,
  ProfileFrameTier.platinum: 42,
  ProfileFrameTier.diamond: 75,
  ProfileFrameTier.legendary: 140,
  ProfileFrameTier.mythic: 320,
  ProfileFrameTier.immortal: 640,
  ProfileFrameTier.infinity: 1200,
};

const _nicknames = <ProfileFrameTier, String>{
  ProfileFrameTier.neutral: 'Deniz Yılmaz',
  ProfileFrameTier.bronze: 'Ayşe Kaya',
  ProfileFrameTier.silver: 'Mert Demir',
  ProfileFrameTier.gold: 'Elif Arslan',
  ProfileFrameTier.platinum: 'Serap Aydın',
  ProfileFrameTier.diamond: 'Can Öztürk',
  ProfileFrameTier.legendary: 'Zeynep Kurt',
  ProfileFrameTier.mythic: 'Emre Şahin',
  ProfileFrameTier.immortal: 'Selin Acar',
  ProfileFrameTier.infinity: 'Gökhan Aydın',
};

Future<Uint8List> _paintRealisticAvatarPng({
  required Color skin,
  required Color hair,
  required int seed,
}) async {
  const size = 128.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final center = const Offset(size / 2, size / 2);
  canvas.drawCircle(center, size / 2, Paint()..color = const Color(0xFF1A2438));
  canvas.drawCircle(
    center.translate(0, 6),
    46,
    Paint()..color = skin,
  );
  canvas.drawOval(
    Rect.fromCenter(center: center.translate(0, -28), width: 88, height: 52),
    Paint()..color = hair,
  );
  canvas.drawCircle(center.translate(-14, 0), 5, Paint()..color = const Color(0xFF1B1B1B));
  canvas.drawCircle(center.translate(14, 0), 5, Paint()..color = const Color(0xFF1B1B1B));
  canvas.drawArc(
    Rect.fromCenter(center: center.translate(0, 14), width: 28, height: 16),
    0.15,
    2.8,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF5A3A2A),
  );
  // Seed-tinted cheek to differentiate avatars.
  canvas.drawCircle(
    center.translate(-22, 10),
    4,
    Paint()..color = Color.fromARGB(90, 200, 80 + (seed % 40), 80),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

final class _AvatarHttpOverrides extends HttpOverrides {
  _AvatarHttpOverrides(this.pngByHostSuffix);

  final Map<String, Uint8List> pngByHostSuffix;

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _AvatarClient(pngByHostSuffix);
}

final class _AvatarClient implements HttpClient {
  _AvatarClient(this.pngByHostSuffix);

  final Map<String, Uint8List> pngByHostSuffix;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _AvatarRequest(pngByHostSuffix[url.pathSegments.last] ?? pngByHostSuffix.values.first);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _AvatarRequest implements HttpClientRequest {
  _AvatarRequest(this.bytes);

  final Uint8List bytes;

  @override
  bool followRedirects = false;

  @override
  Future<HttpClientResponse> close() async => _AvatarResponse(bytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _AvatarResponse extends Stream<List<int>> implements HttpClientResponse {
  _AvatarResponse(this.bytes);

  final Uint8List bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  bool get isRedirect => false;

  @override
  HttpHeaders get headers => _EmptyHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _EmptyHeaders implements HttpHeaders {
  @override
  String? value(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PrivateProgression _privateFor(ProfileFrameTier tier) {
  final level = _tierLevels[tier]!;
  final threshold = ProgressionMath.thresholdXp(level);
  final next = ProgressionMath.thresholdXp(level + 1);
  final into = ((next - threshold) * 0.45).round();
  return PrivateProgression(
    level: level,
    frameTier: tier,
    totalXP: threshold + into,
    xpIntoLevel: into,
    xpRequiredForNextLevel: next - threshold,
    ruleVersion: 'progression-001.v1',
    revision: level,
  );
}

Widget _themeWrap({
  required Brightness brightness,
  required Widget child,
  required Locale locale,
}) {
  final dark = brightness == Brightness.dark;
  return MaterialApp(
    locale: locale,
    theme: ThemeData(
      brightness: brightness,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: dark ? GameTokens.bgDeep : const Color(0xFFF3F5F8),
      textTheme: Typography.material2021(platform: TargetPlatform.iOS).black.apply(
        fontFamily: 'Roboto',
        bodyColor: dark ? GameTokens.textPrimary : const Color(0xFF152038),
        displayColor: dark ? GameTokens.textPrimary : const Color(0xFF152038),
      ),
    ),
    home: TournamentLocale(
      locale: locale,
      child: Scaffold(
        backgroundColor: dark ? GameTokens.bgDeep : const Color(0xFFF3F5F8),
        body: child,
      ),
    ),
  );
}

/// Production-bound UAT sheets — real ProfileFrame / ProfileHero output.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, Uint8List> avatars;

  setUpAll(() async {
    await loadMaterialFontsForGoldens();
    avatars = {};
    var i = 0;
    for (final tier in ProfileFrameTier.values) {
      final id = 'avatar-${tier.wire}';
      avatars[id] = await _paintRealisticAvatarPng(
        skin: Color.fromARGB(255, 210 - i * 8, 170 - i * 4, 140),
        hair: Color.fromARGB(255, 40 + i * 12, 30 + i * 6, 20),
        seed: i,
      );
      i += 1;
    }
  });

  setUp(() {
    HttpOverrides.global = _AvatarHttpOverrides(avatars);
  });
  tearDown(() {
    HttpOverrides.global = null;
  });

  String photoFor(ProfileFrameTier tier) =>
      'https://lh3.googleusercontent.com/avatar-${tier.wire}';

  testWidgets('production contact sheet dark — all tiers profile+compact',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _themeWrap(
        brightness: Brightness.dark,
        locale: const Locale('en'),
        child: Center(
          child: RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final tier in ProfileFrameTier.values)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ProfileFrame(
                          photoUrl: photoFor(tier),
                          semanticLabel: _nicknames[tier]!,
                          frameTier: tier,
                          layout: ProfileFrameLayout.profile,
                        ),
                        const SizedBox(height: 6),
                        ProfileFrame(
                          photoUrl: photoFor(tier),
                          semanticLabel: _nicknames[tier]!,
                          frameTier: tier,
                          layout: ProfileFrameLayout.compact,
                        ),
                        const SizedBox(height: 6),
                        ProfileLevelChip(level: _tierLevels[tier]!),
                        Text(
                          '${TournamentCopy(const Locale('en')).profileFramePrestigeName(tier)} / '
                          '${TournamentCopy(const Locale('tr')).profileFramePrestigeName(tier)}',
                          style: const TextStyle(
                            color: GameTokens.textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactPhotoSize, 28);
    expect(find.textContaining('/'), findsWidgets);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/production_frame_contact_sheet_dark.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);

  testWidgets('production contact sheet light — all tiers', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _themeWrap(
        brightness: Brightness.light,
        locale: const Locale('tr'),
        child: Center(
          child: RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final tier in ProfileFrameTier.values)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ProfileFrame(
                          photoUrl: photoFor(tier),
                          semanticLabel: _nicknames[tier]!,
                          frameTier: tier,
                          layout: ProfileFrameLayout.profile,
                        ),
                        const SizedBox(height: 6),
                        ProfileLevelChip(level: _tierLevels[tier]!),
                        Text(
                          '${TournamentCopy(const Locale('en')).profileFramePrestigeName(tier)}\n'
                          '${TournamentCopy(const Locale('tr')).profileFramePrestigeName(tier)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF3A4A62),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/production_frame_contact_sheet_light.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);

  testWidgets('own / public / preview heroes use production frames', (tester) async {
    await tester.binding.setSurfaceSize(const Size(980, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final platinum = _privateFor(ProfileFrameTier.platinum);
    final legendary = PublicProgression(level: 140, frameTier: ProfileFrameTier.legendary);
    final mythic = PublicProgression(level: 320, frameTier: ProfileFrameTier.mythic);

    await tester.pumpWidget(
      _themeWrap(
        brightness: Brightness.dark,
        locale: const Locale('en'),
        child: Center(
          child: RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        const Text('OWN', style: TextStyle(color: GameTokens.textSecondary)),
                        ProfileHero(
                          nickname: _nicknames[ProfileFrameTier.platinum]!,
                          photoUrl: photoFor(ProfileFrameTier.platinum),
                          showcase: const [],
                          verified: true,
                          progressionEnabled: true,
                          privateProgression: platinum,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        const Text('PUBLIC', style: TextStyle(color: GameTokens.textSecondary)),
                        ProfileHero(
                          nickname: _nicknames[ProfileFrameTier.legendary]!,
                          photoUrl: photoFor(ProfileFrameTier.legendary),
                          showcase: const [],
                          verified: true,
                          progressionEnabled: true,
                          publicProgression: legendary,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        const Text('PREVIEW', style: TextStyle(color: GameTokens.textSecondary)),
                        ProfileHero(
                          nickname: _nicknames[ProfileFrameTier.mythic]!,
                          photoUrl: photoFor(ProfileFrameTier.mythic),
                          showcase: const [],
                          verified: true,
                          progressionEnabled: true,
                          publicProgression: mythic,
                          onPreview: () {},
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lv 42'), findsOneWidget);
    expect(find.text('Lv 140'), findsOneWidget);
    expect(find.text('Lv 320'), findsOneWidget);
    expect(find.byKey(const Key('profile-hero-xp-progress')), findsOneWidget);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/production_frame_own_public_preview_dark.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);

  testWidgets('compact leaderboard rows — production frames + readable levels',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final rows = [
      ProfileFrameTier.gold,
      ProfileFrameTier.diamond,
      ProfileFrameTier.legendary,
      ProfileFrameTier.immortal,
      ProfileFrameTier.infinity,
    ];

    await tester.pumpWidget(
      _themeWrap(
        brightness: Brightness.dark,
        locale: const Locale('en'),
        child: Center(
          child: RepaintBoundary(
            child: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < rows.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                color: GameTokens.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          ProfileFrame(
                            photoUrl: photoFor(rows[i]),
                            semanticLabel: _nicknames[rows[i]]!,
                            frameTier: rows[i],
                            layout: ProfileFrameLayout.compact,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _nicknames[rows[i]]!,
                                  style: const TextStyle(
                                    color: GameTokens.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                                Text(
                                  TournamentCopy(const Locale('en'))
                                      .profileFramePrestigeName(rows[i]),
                                  style: const TextStyle(
                                    color: GameTokens.textSecondary,
                                    fontSize: 11,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ProfileLevelChip(level: _tierLevels[rows[i]]!, maxWidth: 88),
                          const SizedBox(width: 8),
                          Text(
                            '${12000 - i * 1370}',
                            style: const TextStyle(
                              color: GameTokens.textSecondary,
                              fontFamily: 'Roboto',
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lv 28'), findsOneWidget);
    expect(find.text('Lv 1200'), findsOneWidget);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/production_frame_leaderboard_compact_dark.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);
}
