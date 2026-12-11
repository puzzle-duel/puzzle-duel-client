import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_dynamic_fun_config.dart';

void main() {
  tearDown(() {
    PracticeComboFriendlyConfig.debugOverride = null;
    PracticeDynamicFunConfig.debugOverride = null;
  });

  test('Dynamic Fun requires combo-friendly parent and is independently testable', () {
    PracticeComboFriendlyConfig.debugOverride = true;
    PracticeDynamicFunConfig.debugOverride = true;
    expect(PracticeDynamicFunConfig.enabled, isTrue);

    PracticeDynamicFunConfig.debugOverride = false;
    expect(PracticeDynamicFunConfig.enabled, isFalse);

    PracticeComboFriendlyConfig.debugOverride = false;
    PracticeDynamicFunConfig.debugOverride = true;
    expect(PracticeDynamicFunConfig.enabled, isFalse);
  });
}
