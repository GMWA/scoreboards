import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'package:scoreboards/core/crash_reporting.dart';
import 'package:scoreboards/core/log.dart';

import 'log_capture.dart';

void main() {
  final records = captureLogs();

  test('lines below LOG_LEVEL are dropped, WARN is an alias', () {
    dotenv.env['LOG_LEVEL'] = 'warn';
    addTearDown(() => dotenv.env.remove('LOG_LEVEL'));
    const log = Log('test');
    log.debug('hidden');
    log.info('hidden');
    log.warn('shown');
    log.error('shown too');
    expect(records().map((r) => r.level), [LogLevel.warning, LogLevel.error]);
  });

  test('debug builds log everything by default', () {
    const Log('test').debug('details');
    expect(records().single.message, 'details');
  });

  test('parses levels', () {
    expect(parseLogLevel('Warning'), LogLevel.warning);
    expect(parseLogLevel(' ERROR '), LogLevel.error);
    expect(parseLogLevel('verbose'), isNull);
    expect(parseLogLevel(null), isNull);
  });

  test('masks sensitive field names and secrets in text', () {
    const Log('test').warn('Sync failed for fan@example.com', fields: {
      'push_token': 'abc',
      'nested': {'refresh': 'r', 'count': 3},
      'note': 'Bearer abcdefghijklmnop',
      'fcm': 'dGVzdHRva2VuMTIz:APA91bHPRgkFabcdef',
      'team_id': 4,
    });
    final record = records().single;
    expect(record.message, 'Sync failed for [EMAIL]');
    expect(record.fields, {
      'push_token': redacted,
      'nested': {'refresh': redacted, 'count': 3},
      'note': 'Bearer $redacted',
      'fcm': redacted,
      'team_id': 4,
    });
  });

  test('formats one readable console line', () {
    const Log('favorites').warn('Sync failed',
        fields: {'status': 503}, error: StateError('boom'));
    expect(records().single.format(),
        'WARNING  favorites  Sync failed  status=503  error=Bad state: boom');
  });

  test('request IDs look like the backend\'s', () {
    expect(newRequestId(), matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(newRequestId(), isNot(newRequestId()));
  });

  test('Sentry events and breadcrumbs are masked too', () {
    final event = SentryEvent(
      exceptions: [
        SentryException(
            type: 'X', value: 'token eyJhbGciOi.eyJzdWIiOi.c2lnbmF0dXJl')
      ],
      message: SentryMessage('mail fan@example.com'),
    );
    final cleaned = redactEvent(event);
    expect(cleaned.exceptions!.single.value, 'token $redacted');
    expect(cleaned.message!.formatted, 'mail [EMAIL]');

    final crumb = redactBreadcrumb(Breadcrumb(
      message: 'to fan@example.com',
      data: {'authorization': 'x', 'path': '/teams/'},
    ))!;
    expect(crumb.message, 'to [EMAIL]');
    expect(crumb.data, {'authorization': redacted, 'path': '/teams/'});
  });
}
