import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:scoreboards/core/api/api_exception.dart';
import 'package:scoreboards/core/log.dart';
import 'package:scoreboards/core/log_failure.dart';

import 'log_capture.dart';

void main() {
  final records = captureLogs();
  const log = Log('test');

  test(
      'an API failure is a WARN with its request ID (the call is logged already)',
      () {
    logFailure(
      log,
      'Favorites sync failed',
      const ApiException(ApiErrorKind.server,
          statusCode: 503, requestId: 'abc123def456'),
      StackTrace.current,
    );
    final record = records().single;
    expect(record.level, LogLevel.warning);
    expect(record.fields,
        {'request_id': 'abc123def456', 'error_kind': 'server', 'status': 503});
  });

  test('anything else is a bug: an ERROR with its stack trace', () {
    final stack = StackTrace.current;
    logFailure(log, 'Could not read', const FormatException('bad json'), stack);
    final record = records().single;
    expect(record.level, LogLevel.error);
    expect(record.error, isA<FormatException>());
    expect(record.stackTrace, stack);
  });

  test('a failing provider is logged with its name and argument', () async {
    final failing = FutureProvider.family<int, String>(
      (ref, slug) => throw const FormatException('bad json'),
      name: 'teamBySlug',
    );
    final container = ProviderContainer(
      observers: [LogProviderFailures()],
      retry: (_, __) => null,
    );
    addTearDown(container.dispose);
    await expectLater(
        container.read(failing('lions').future), throwsFormatException);

    final record = records().single;
    expect(record.level, LogLevel.error);
    expect(record.logger, 'providers');
    expect(record.fields, {'provider': 'teamBySlug', 'argument': 'lions'});
  });
}
