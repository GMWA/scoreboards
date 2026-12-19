import 'package:dio/dio.dart';

import 'package:scoreboards/core/log.dart';

const requestIdHeader = 'X-Request-ID';
const _startedKey = 'log_started_at';

const _log = Log('api');

/// Gives every API call an X-Request-ID, which the backend logs on its own
/// lines, and logs the calls that fail, without their query string:
/// - a 5xx: ERROR, reported to Sentry;
/// - no answer (offline, a timeout): WARN, routine on a phone;
/// - a 4xx: INFO (an unknown slug, a refused vote).
class RequestLoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers[requestIdHeader] = newRequestId();
    options.extra[_startedKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final status = err.response?.statusCode;
    final started = options.extra[_startedKey];
    final fields = <String, Object?>{
      'request_id': requestIdOf(options),
      'api_path': options.uri.path,
      'http_method': options.method,
      if (status != null) 'status': status,
      if (started is DateTime)
        'duration_ms': DateTime.now().difference(started).inMilliseconds,
    };
    final call = '${options.method} ${options.uri.path}';
    if (status == null) {
      _log.warn('API $call failed: ${err.type.name}',
          fields: {...fields, 'error_kind': err.type.name});
    } else if (status >= 500) {
      _log.error('API $call returned $status',
          fields: fields,
          // One Sentry issue per method and status, whatever the path's ids.
          fingerprint: ['api-error', options.method, '$status']);
    } else {
      _log.info('API $call returned $status', fields: fields);
    }
    handler.next(err);
  }
}

/// The ID the interceptor gave [options]; null before it ran.
String? requestIdOf(RequestOptions options) {
  final value = options.headers[requestIdHeader];
  return value is String ? value : null;
}
