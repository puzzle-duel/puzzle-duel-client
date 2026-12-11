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
    expect(seen['/v1/tournament/claims/daily'], kClientRankedRulesHeader);
    expect(seen['/v1/profile/me'], isNull);
    expect(claim.status, 426);
    expect(claim.error, 'CLIENT_UPGRADE_REQUIRED');
  });
}
