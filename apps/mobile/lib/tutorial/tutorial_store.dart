import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Device-local tutorial completion. Never stores account, score, or ads.
final class TutorialStore {
  TutorialStore(this.file);

  factory TutorialStore.forDirectory(Directory directory) =>
      TutorialStore(File('${directory.path}/pzd-tutorial.json'));

  final File file;

  TutorialRecord load() {
    if (!file.existsSync()) return const TutorialRecord();
    try {
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is! Map) return const TutorialRecord();
      return TutorialRecord(
        completed: raw['completed'] == true,
        skipped: raw['skipped'] == true,
      );
    } catch (_) {
      return const TutorialRecord();
    }
  }

  void save(TutorialRecord record) {
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      jsonEncode({'completed': record.completed, 'skipped': record.skipped}),
    );
  }

  void markCompleted() => save(const TutorialRecord(completed: true));

  void markSkipped() {
    final current = load();
    save(TutorialRecord(completed: current.completed, skipped: true));
  }
}

final class TutorialRecord {
  const TutorialRecord({this.completed = false, this.skipped = false});

  final bool completed;
  final bool skipped;

  bool get seen => completed || skipped;
}

/// First-launch policy. Existing installs with prior local evidence are not
/// forced through tutorial. Widget tests skip auto-present unless opted in.
abstract final class TutorialLaunchPolicy {
  @visibleForTesting
  static bool? debugAutoPresentOverride;

  static bool shouldAutoPresent(Directory directory) {
    final override = debugAutoPresentOverride;
    if (override != null) return override;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    final store = TutorialStore.forDirectory(directory);
    if (store.file.existsSync()) return !store.load().seen;
    if (_hasPriorInstallEvidence(directory)) {
      store.save(const TutorialRecord(completed: true));
      return false;
    }
    return true;
  }

  static bool _hasPriorInstallEvidence(Directory directory) {
    if (File('${directory.path}/pzd-settings.json').existsSync()) return true;
    if (!directory.existsSync()) return false;
    for (final entity in directory.listSync()) {
      final name = entity.uri.pathSegments.isEmpty
          ? entity.path
          : entity.uri.pathSegments.last;
      if (name.startsWith('practice') ||
          name.contains('identity') ||
          name.startsWith('pzd-practice') ||
          name.startsWith('pzd-identity')) {
        return true;
      }
    }
    return false;
  }
}
