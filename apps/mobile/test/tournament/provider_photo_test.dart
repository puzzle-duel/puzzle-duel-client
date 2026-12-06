import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('provider photo URL allowlist rejects unsafe hosts, ports and redirects', () {
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://lh3.googleusercontent.com/a/ok',
      ),
      isTrue,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl('http://lh3.googleusercontent.com/a/ok'),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl('https://evil.example/a.png'),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://user:pass@lh3.googleusercontent.com/a/ok',
      ),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://lh3.googleusercontent.com:8443/a/ok',
      ),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://lh3.googleusercontent.com/a/ok?redirect=https://evil',
      ),
      isFalse,
    );
    expect(ProviderPhoto.isAllowedProviderPhotoUrl(null), isFalse);
  });

  testWidgets('URL change keys Image; logout and account-switch clear network image', (
    tester,
  ) async {
    final delayed = Completer<void>();
    String? photoUrl = 'https://lh3.googleusercontent.com/a/ok';

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: Column(
                children: [
                  ProviderPhoto(
                    key: const Key('subject-photo'),
                    photoUrl: photoUrl,
                    size: 40,
                  ),
                  TextButton(
                    key: const Key('switch-url'),
                    onPressed: () {
                      setState(() {
                        photoUrl = 'https://lh3.googleusercontent.com/a/other';
                      });
                    },
                    child: const Text('switch'),
                  ),
                  TextButton(
                    key: const Key('logout-clear'),
                    onPressed: () {
                      ProviderPhoto.clearImageCache();
                      setState(() => photoUrl = null);
                    },
                    child: const Text('logout'),
                  ),
                  TextButton(
                    key: const Key('account-switch'),
                    onPressed: () async {
                      ProviderPhoto.clearImageCache();
                      setState(() => photoUrl = null);
                      await delayed.future;
                      setState(() {
                        photoUrl = 'https://lh4.googleusercontent.com/a/next-account';
                      });
                    },
                    child: const Text('switch-account'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('https://lh3.googleusercontent.com/a/ok')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('switch-url')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('https://lh3.googleusercontent.com/a/ok')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('https://lh3.googleusercontent.com/a/other')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('logout-clear')));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.person), findsOneWidget);

    await tester.tap(find.byKey(const Key('account-switch')));
    await tester.pump();
    // Delayed completion must not keep a previous account Image mounted.
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.person), findsOneWidget);

    delayed.complete();
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('https://lh4.googleusercontent.com/a/next-account')),
      findsOneWidget,
    );
  });

  testWidgets('blocked or disallowed URL never paints Image.network', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProviderPhoto(
            photoUrl: 'https://evil.example/steal.png',
            size: 32,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.person), findsOneWidget);
  });
}
