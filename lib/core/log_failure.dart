import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:scoreboards/core/api/api_exception.dart';
import 'package:scoreboards/core/api/request_logging.dart';
import 'package:scoreboards/core/log.dart';

/// For a caught failure. An API failure was already logged by the HTTP
/// interceptor (and reported if the backend failed): a WARN here adds what
/// the app was doing. Anything else is a bug in the app (a parsing error, a
/// null): an ERROR, reported to Sentry with its stack trace.
void logFailure(
  Log log,
  String message,
  Object error,
  StackTrace stackTrace, {
  Map<String, Object?> fields = const {},
}) {
  final requestId = switch (error) {
    ApiException(:final requestId) => requestId,
    DioException(:final requestOptions) => requestIdOf(requestOptions),
    _ => null,
  };
  if (error is ApiException || error is DioException) {
    log.warn(message, fields: {
      ...fields,
      if (requestId != null) 'request_id': requestId,
      if (error is ApiException) 'error_kind': error.kind.name,
      if (error is ApiException && error.statusCode != null)
        'status': error.statusCode,
    });
  } else {
    log.error(message, fields: fields, error: error, stackTrace: stackTrace);
  }
}

/// Logs the providers that fail. Screens show those failures with a Retry
/// button, so without this, a bug in loading or reading data would never
/// reach Sentry.
final class LogProviderFailures extends ProviderObserver {
  static const _log = Log('providers');

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final provider = context.provider;
    logFailure(_log, 'A provider failed', error, stackTrace, fields: {
      'provider': provider.name ?? provider.runtimeType.toString(),
      if (provider.argument != null) 'argument': '${provider.argument}',
    });
  }
}
