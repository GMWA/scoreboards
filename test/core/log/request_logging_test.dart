import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:scoreboards/core/api/api_exception.dart';
import 'package:scoreboards/core/api/request_logging.dart';
import 'package:scoreboards/core/log.dart';

import '../../helpers/fake_http.dart';
import 'log_capture.dart';

void main() {
  final records = captureLogs();

  ({Dio dio, FakeAdapter api}) loggedDio(FakeHandler handler) {
    final fake = fakeDio(handler);
    fake.dio.interceptors.add(RequestLoggingInterceptor());
    return fake;
  }

  test('every call carries a new X-Request-ID; a success logs nothing',
      () async {
    final fake = loggedDio((_) async => jsonBody(200, {'ok': true}));
    await fake.dio.get<void>('/teams/');
    await fake.dio.get<void>('/teams/');
    final ids = fake.api.requests.map(requestIdOf).toList();
    expect(ids, everyElement(matches(RegExp(r'^[0-9a-f]{32}$'))));
    expect(ids.toSet(), hasLength(2));
    expect(records(), isEmpty);
  });

  test('a 5xx is an ERROR with its request ID, without the query string',
      () async {
    final fake = loggedDio((_) async => jsonBody(502, null));
    final error = await getJson<Object?>(fake.dio, '/matchs/',
            query: {'email': 'fan@example.com'})
        .then<Object?>((_) => null, onError: (Object e) => e);

    final record = records().single;
    final sent = requestIdOf(fake.api.requests.single);
    expect(record.level, LogLevel.error);
    expect(record.message, 'API GET /api/v1/matchs/ returned 502');
    expect(record.fields['request_id'], sent);
    expect(record.fingerprint, ['api-error', 'GET', '502']);
    expect('${record.fields}', isNot(contains('example.com')));
    // The screen's exception carries the same ID.
    expect((error! as ApiException).requestId, sent);
  });

  test('no answer is a WARN (routine on a phone), a 4xx an INFO', () async {
    await loggedDio(offline)
        .dio
        .get<void>('/teams/')
        .catchError((_) => Response<void>(requestOptions: RequestOptions()));
    await loggedDio((_) async => jsonBody(404, {'detail': 'Not found.'}))
        .dio
        .get<void>('/players/slug/x/')
        .catchError((_) => Response<void>(requestOptions: RequestOptions()));
    expect(records().map((r) => r.level), [LogLevel.warning, LogLevel.info]);
    expect(records().first.fields['error_kind'], 'connectionError');
    expect(records().last.fields['status'], 404);
  });
}
