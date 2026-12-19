import 'package:flutter_test/flutter_test.dart';

import 'package:scoreboards/core/log.dart';

/// Collects the log lines of each test; read them with the returned function.
List<LogRecord> Function() captureLogs() {
  final records = <LogRecord>[];
  void Function(LogRecord)? previous;
  setUp(() {
    records.clear();
    previous = debugLogSink;
    debugLogSink = records.add;
  });
  tearDown(() => debugLogSink = previous);
  return () => records;
}
