import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_award_receipt.dart';

void main() {
  final fixtureFile = File(
    'test/progression/fixtures/progression_award_receipt.official_series.v1.json',
  );

  test('parses canonical backend fixture', () {
    final raw = jsonDecode(fixtureFile.readAsStringSync());
    final receipt = ProgressionAwardReceipt.tryParse(raw);
    expect(receipt, isNotNull);
    expect(receipt!.sourceType, 'official_series');
    expect(receipt.xpDelta, 100);
    expect(receipt.previousLevel, 1);
    expect(receipt.awardedLevel, 2);
    expect(receipt.levelsGained, 1);
    expect(receipt.awardedTotalXP, 100);
    expect(receipt.revision, 1);
    expect(
      receipt.canonicalSourceKey,
      'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    );
  });

  test('rejects xpDelta other than +100 and inconsistent totals', () {
    final bad = Map<String, Object?>.from(
      jsonDecode(fixtureFile.readAsStringSync()) as Map,
    );
    bad['xpDelta'] = 50;
    expect(ProgressionAwardReceipt.tryParse(bad), isNull);
    bad['xpDelta'] = 100;
    bad['awardedTotalXP'] = 999;
    expect(ProgressionAwardReceipt.tryParse(bad), isNull);
  });

  test('rejects granted false, missing fields, and inconsistent frame', () {
    expect(ProgressionAwardReceipt.tryParse({'granted': false}), isNull);
    expect(ProgressionAwardReceipt.tryParse({'granted': true}), isNull);
    final bad = Map<String, Object?>.from(
      jsonDecode(fixtureFile.readAsStringSync()) as Map,
    );
    bad['frameTier'] = 'gold';
    expect(ProgressionAwardReceipt.tryParse(bad), isNull);
    bad['frameTier'] = 'neutral';
    bad['levelsGained'] = 99;
    expect(ProgressionAwardReceipt.tryParse(bad), isNull);
    bad['levelsGained'] = 1;
    bad['xpDelta'] = 0;
    expect(ProgressionAwardReceipt.tryParse(bad), isNull);
  });
}
