import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('release R8 keeps only the WorkDatabase_Impl no-arg constructor', () {
    final root = Directory.current.path.endsWith('apps/mobile')
        ? Directory.current
        : Directory('apps/mobile');
    final rules = File('${root.path}/android/app/proguard-rules.pro')
        .readAsStringSync();
    final gradle = File('${root.path}/android/app/build.gradle.kts')
        .readAsStringSync();

    expect(
      rules,
      contains('-keepclassmembers class androidx.work.impl.WorkDatabase_Impl'),
    );
    expect(rules, contains('public <init>();'));
    expect(rules.contains('-keep class androidx.work.**'), isFalse);
    expect(rules.contains('minifyEnabled'), isFalse);
    expect(gradle.contains('isMinifyEnabled = false'), isFalse);
    expect(gradle.contains('isShrinkResources = false'), isFalse);
  });
}
