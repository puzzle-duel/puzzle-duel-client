import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/wombo_xp.dart';

void main() {
  test('owner examples and half-up boundaries match backend', () {
    const cases = {
      0: 0, 4999: 0, 5000: 1, 14999: 1, 15000: 2,
      29999: 3, 30000: 3, 300000: 30, 304000: 30,
      304999: 30, 305000: 31, 310000: 31, 2147483647: 214748, 2147483648: 214748,
      9007199254740991: 900719925474,
    };
    for (final entry in cases.entries) {
      expect(womboXpForScore(entry.key), entry.value, reason: 'score=${entry.key}');
    }
    expect(() => womboXpForScore(-1), throwsRangeError);
    expect(() => womboXpForScore(9007199254740992), throwsRangeError);
  });
}
