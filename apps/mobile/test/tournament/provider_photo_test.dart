import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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

  test('fetchAllowlistedPhotoBytes refuses off-allowlist redirect destinations', () async {
    final client = _ScriptedRedirectClient([
      _ScriptedHop.redirect('https://evil.example/steal.png'),
    ]);
    await expectLater(
      () => ProviderPhoto.fetchAllowlistedPhotoBytes(
        'https://lh3.googleusercontent.com/a/ok',
        client: client,
      ),
      throwsA(isA<SocketException>()),
    );
  });

  test('fetchAllowlistedPhotoBytes accepts same-allowlist redirect hops', () async {
    final png = Uint8List.fromList(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    ]);
    final client = _ScriptedRedirectClient([
      _ScriptedHop.redirect('https://lh4.googleusercontent.com/a/final'),
      _ScriptedHop.bytes(png),
    ]);
    final bytes = await ProviderPhoto.fetchAllowlistedPhotoBytes(
      'https://lh3.googleusercontent.com/a/start',
      client: client,
    );
    expect(bytes, png);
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
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.person), findsOneWidget);

    delayed.complete();
    await tester.pump();
    expect(
      find.byKey(ValueKey<String>('https://lh4.googleusercontent.com/a/next-account')),
      findsOneWidget,
    );
  });

  testWidgets('unsafe redirect destination fails closed to person icon', (tester) async {
    HttpOverrides.global = _UnsafeRedirectOverrides();
    addTearDown(() => HttpOverrides.global = null);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProviderPhoto(
            photoUrl: 'https://lh3.googleusercontent.com/a/ok',
            size: 32,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byIcon(Icons.person), findsOneWidget);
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

final class _ScriptedHop {
  const _ScriptedHop.redirect(this.location) : bytes = null;
  const _ScriptedHop.bytes(this.bytes) : location = null;

  final String? location;
  final Uint8List? bytes;
}

final class _ScriptedRedirectClient implements HttpClient {
  _ScriptedRedirectClient(this.hops);

  final List<_ScriptedHop> hops;
  var _index = 0;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    if (_index >= hops.length) {
      throw StateError('no scripted hop for $url');
    }
    final hop = hops[_index++];
    return _ScriptedRequest(hop);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ScriptedRequest implements HttpClientRequest {
  _ScriptedRequest(this.hop);

  final _ScriptedHop hop;
  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async => _ScriptedResponse(hop);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ScriptedResponse extends Stream<List<int>> implements HttpClientResponse {
  _ScriptedResponse(this.hop);

  final _ScriptedHop hop;

  @override
  int get statusCode =>
      hop.location != null ? HttpStatus.temporaryRedirect : HttpStatus.ok;

  @override
  bool get isRedirect => hop.location != null;

  @override
  HttpHeaders get headers => _ScriptedHeaders(hop.location);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final data = hop.bytes ?? const <int>[];
    return Stream<List<int>>.fromIterable(<List<int>>[data]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ScriptedHeaders implements HttpHeaders {
  _ScriptedHeaders(this.location);

  final String? location;

  @override
  String? value(String name) {
    if (name.toLowerCase() == HttpHeaders.locationHeader && location != null) {
      return location;
    }
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _UnsafeRedirectOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _ScriptedRedirectClient([
      const _ScriptedHop.redirect('https://evil.example/steal.png'),
    ]);
  }
}
