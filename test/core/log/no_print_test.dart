import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Logs go through lib/core/log.dart (levels, redaction, Sentry): flutter_lints
/// already refuses print(), this refuses debugPrint() too.
void main() {
  test('no print or debugPrint outside the logger', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path.endsWith('core/log.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'\b(debugPrint|print)\(').hasMatch(lines[i]) &&
            !lines[i].trimLeft().startsWith('//')) {
          offenders.add('${file.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'use Log from lib/core/log.dart');
  });
}
