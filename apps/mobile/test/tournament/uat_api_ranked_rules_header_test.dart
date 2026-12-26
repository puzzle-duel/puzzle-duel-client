import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

void main() {
  test('tournament requests carry x-pzd-ranked-rules; others do not', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final seen = <String, String?>{};
    server.listen((request) async {
      seen[request.uri.path] = request.headers.value('x-pzd-ranked-rules');
      request.response.statusCode = 426;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'error': 'CLIENT_UPGRADE_REQUIRED'}));
      await request.response.close();
    });
    final api = UatApi(
      baseUrl: 'http://127.0.0.1:${server.port}',
      bearer: 'Bearer test',
    );
    final claim = await api.post('/v1/tournament/claims/daily');
    await api.get('/v1/profile/me');
    expect(seen['/v1/tournament/claims/daily'], clientRankedRulesHeader);
    expect(seen['/v1/profile/me'], isNull);
    expect(claim.status, 426);
    expect(claim.error, 'CLIENT_UPGRADE_REQUIRED');
  });
  test('Wombo replay pins verified bearer and excludes ranked secret', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var providerCalls = 0;
    server.listen((request) async {
      expect(request.uri.path, '/v1/wombo/replay');
      expect(request.headers.value('authorization'), 'Bearer old-player-token');
      expect(request.headers.value('x-pzd-session-secret'), isNull);
      expect(request.headers.value('x-pzd-ranked-rules'), isNull);
      expect(request.headers.value('x-request-id'), isNotEmpty);
      expect(jsonDecode(await utf8.decoder.bind(request).join()), {'seed': 7});
      request.response.statusCode = 201;
      request.response.write(jsonEncode({'verified': true}));
      await request.response.close();
    });
    final api = UatApi(
      baseUrl: 'http://127.0.0.1:${server.port}',
      bearer: 'new-player-token',
      sessionSecret: 'new-player-ranked-secret',
      accessTokenProvider: () async {
        providerCalls++;
        return 'new-player-token';
      },
    );
    addTearDown(api.close);
    final reply = await api.postWomboReplay(
      {'seed': 7},
      accessToken: 'old-player-token',
    );
    expect(reply.status, 201);
    expect(reply.map['verified'], true);
    expect(providerCalls, 0);
  });
}
