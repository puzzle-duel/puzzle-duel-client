import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/approved_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/bundled_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

void main() {
  testWidgets('approved avatar shows a cached jpeg and falls back when blocked', (tester) async {
    final jpeg = base64Decode(
      '/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxISEhUTEhIVFhUYGBgYGBgYGBgYGBgYGBgYGBgYGBgYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lICUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAQABAAIDAQEAAQAB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAb/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAAX/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCfA//Z',
    );
    const publicId = '11111111-1111-4111-8111-111111111111';
    ApprovedAvatarCache.instance.clear();
    ApprovedAvatarCache.instance.store(
      generation: ApprovedAvatarCache.instance.generation,
      epoch: 1,
      origin: 'http://127.0.0.1:9',
      publicId: publicId,
      revision: 4,
      thumb: false,
      bytes: jpeg,
    );
    final api = UatApi(baseUrl: 'http://127.0.0.1:9', bearer: 'token');

    await tester.pumpWidget(
      MaterialApp(
        home: ApprovedAvatar(
          api: api,
          publicId: publicId,
          revision: 4,
          custom: true,
          fallbackKey: 'avatar_01',
          accountEpoch: 1,
          size: 32,
        ),
      ),
    );
    await tester.pump();
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as MemoryImage).bytes, jpeg);

    ApprovedAvatarCache.instance.invalidate(publicId);
    await tester.pumpWidget(
      MaterialApp(
        home: ApprovedAvatar(
          api: api,
          publicId: publicId,
          revision: 4,
          custom: false,
          fallbackKey: 'avatar_01',
          accountEpoch: 1,
          size: 32,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BundledAvatar), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a stale photo for A does not replace B', (tester) async {
    final queued = <Completer<Uint8List?>>[];
    const origin = 'http://127.0.0.1:9';
    const idA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const idB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    final jpegA = Uint8List.fromList([0xff, 0xd8, 0xa1]);
    final jpegB = _sampleJpeg;
    ApprovedAvatarCache.instance.clear();
    await tester.pumpWidget(
      _loadingAvatar(
        origin: origin,
        publicId: idA,
        epoch: 1,
        custom: true,
        queued: queued,
      ),
    );
    await tester.pumpWidget(
      _loadingAvatar(
        origin: origin,
        publicId: idB,
        epoch: 1,
        custom: true,
        queued: queued,
      ),
    );
    expect(find.byType(Image), findsNothing);
    queued[0].complete(jpegA);
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 1,
        origin: origin,
        publicId: idA,
        revision: 1,
        thumb: false,
      ),
      isNull,
    );
    queued[1].complete(jpegB);
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      isA<MemoryImage>().having((image) => image.bytes, 'bytes', jpegB),
    );
  });

  testWidgets('a blocked photo response cannot refill the cache', (tester) async {
    final queued = <Completer<Uint8List?>>[];
    const origin = 'http://127.0.0.1:9';
    const publicId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    ApprovedAvatarCache.instance.clear();
    await tester.pumpWidget(
      _loadingAvatar(
        origin: origin,
        publicId: publicId,
        epoch: 1,
        custom: true,
        queued: queued,
      ),
    );
    ApprovedAvatarCache.instance.invalidate(publicId);
    await tester.pumpWidget(
      _loadingAvatar(
        origin: origin,
        publicId: publicId,
        epoch: 1,
        custom: false,
        queued: queued,
      ),
    );
    queued.first.complete(Uint8List.fromList([0xff, 0xd8, 0xa1]));
    await tester.pump();
    expect(find.byType(BundledAvatar), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 1,
        origin: origin,
        publicId: publicId,
        revision: 1,
        thumb: false,
      ),
      isNull,
    );
  });

  testWidgets('logout drops an in-flight avatar from the next account', (tester) async {
    final queued = <Completer<Uint8List?>>[];
    const first = 'http://127.0.0.1:9';
    const second = 'http://127.0.0.1:10';
    const publicId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    final jpeg = _sampleJpeg;
    ApprovedAvatarCache.instance.clear();
    await tester.pumpWidget(
      _loadingAvatar(
        origin: first,
        publicId: publicId,
        epoch: 1,
        custom: true,
        queued: queued,
      ),
    );
    await tester.pumpWidget(
      _loadingAvatar(
        origin: second,
        publicId: publicId,
        epoch: 2,
        custom: true,
        queued: queued,
      ),
    );
    queued[0].complete(Uint8List.fromList([0xff, 0xd8, 0xa1]));
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 1,
        origin: first,
        publicId: publicId,
        revision: 1,
        thumb: false,
      ),
      isNull,
    );
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 2,
        origin: second,
        publicId: publicId,
        revision: 1,
        thumb: false,
      ),
      isNull,
    );
    queued[1].complete(jpeg);
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      isA<MemoryImage>().having((image) => image.bytes, 'bytes', jpeg),
    );
  });
}

final _sampleJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxISEhUTEhIVFhUYGBgYGBgYGBgYGBgYGBgYGBgYGBgYHSggGBolGxUVITEhJSkrLi4uFx8zODMtNygtLisBCgoKDg0OGxAQGy0lICUtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLf/AABEIAQABAAIDAQEAAQAB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAb/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAAAAX/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCfA//Z',
);

Widget _loadingAvatar({
  required String origin,
  required String publicId,
  required int epoch,
  required bool custom,
  required List<Completer<Uint8List?>> queued,
}) {
  return MaterialApp(
    home: ApprovedAvatar(
      api: UatApi(baseUrl: origin, bearer: 'token'),
      publicId: publicId,
      revision: 1,
      custom: custom,
      fallbackKey: 'avatar_01',
      accountEpoch: epoch,
      size: 32,
      loadJpeg: (path, {required maxBytes}) {
        final next = Completer<Uint8List?>();
        queued.add(next);
        return next.future;
      },
    ),
  );
}
