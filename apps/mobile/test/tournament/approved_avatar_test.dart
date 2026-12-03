import 'dart:convert';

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
      epoch: 1,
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
}
