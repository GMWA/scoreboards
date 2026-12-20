import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'package:scoreboards/core/sentry_budget.dart';

/// The app's logger: the only place that writes to the console (a test
/// fails on `print` or `debugPrint` anywhere else in lib/).
///
/// - Debug builds: one readable line per log in the console, from
///   LOG_LEVEL in .env (DEBUG by default).
/// - Release builds: nothing in the console, nobody reads a phone's. Lines
///   from INFO up become Sentry breadcrumbs, the trail attached to the next
///   report; an ERROR is reported to Sentry itself, with its stack trace.
/// - Secrets and personal data are masked first, with the backend's rules.
///
///     const _log = Log('favorites');
///     _log.warn('Favorites sync failed', fields: {'teams': 3});
///     _log.error('Could not read the match', error: e, stackTrace: st);
class Log {
  const Log(this.name);

  /// The part of the app, e.g. "api", "push", "favorites".
  final String name;

  void debug(String message, {Map<String, Object?> fields = const {}}) =>
      _emit(LogLevel.debug, name, message, fields, null, null, null);

  void info(String message, {Map<String, Object?> fields = const {}}) =>
      _emit(LogLevel.info, name, message, fields, null, null, null);

  void warn(
    String message, {
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
  }) =>
      _emit(LogLevel.warning, name, message, fields, error, stackTrace, null);

  /// Reported to Sentry. [fingerprint] groups reports whose message varies
  /// (an API path with an id in it) into one issue.
  void error(
    String message, {
    Map<String, Object?> fields = const {},
    Object? error,
    StackTrace? stackTrace,
    List<String>? fingerprint,
  }) =>
      _emit(LogLevel.error, name, message, fields, error, stackTrace,
          fingerprint);
}

enum LogLevel { debug, info, warning, error }

/// "DEBUG", "INFO", "WARN" or "WARNING", "ERROR"; null for anything else.
LogLevel? parseLogLevel(String? value) => switch (value?.trim().toUpperCase()) {
      'DEBUG' => LogLevel.debug,
      'INFO' => LogLevel.info,
      'WARN' || 'WARNING' => LogLevel.warning,
      'ERROR' => LogLevel.error,
      _ => null,
    };

LogLevel _threshold() {
  String? configured;
  try {
    configured = dotenv.maybeGet('LOG_LEVEL');
  } catch (_) {
    // Before .env is loaded (the first lines of main()).
  }
  return parseLogLevel(configured) ??
      (kReleaseMode ? LogLevel.info : LogLevel.debug);
}

/// One log line, after redaction.
@immutable
class LogRecord {
  const LogRecord({
    required this.level,
    required this.logger,
    required this.message,
    required this.fields,
    this.error,
    this.stackTrace,
    this.fingerprint,
  });

  final LogLevel level;
  final String logger;
  final String message;
  final Map<String, Object?> fields;
  final Object? error;
  final StackTrace? stackTrace;
  final List<String>? fingerprint;

  /// The console line: `WARN  favorites  Favorites sync failed  status=503`.
  String format() {
    final parts = [
      level.name.toUpperCase().padRight(7),
      logger,
      message,
      for (final entry in fields.entries) '${entry.key}=${entry.value}',
      if (error != null) 'error=${redactText(error.toString())}',
    ];
    return parts.join('  ');
  }
}

/// Replaces where lines go, for tests.
@visibleForTesting
void Function(LogRecord record)? debugLogSink;

void _emit(
  LogLevel level,
  String logger,
  String message,
  Map<String, Object?> fields,
  Object? error,
  StackTrace? stackTrace,
  List<String>? fingerprint,
) {
  if (level.index < _threshold().index) return;
  final record = LogRecord(
    level: level,
    logger: logger,
    message: redactText(message),
    fields: redactFields(fields),
    error: error,
    stackTrace: stackTrace,
    fingerprint: fingerprint,
  );
  final sink = debugLogSink;
  if (sink != null) {
    sink(record);
    return;
  }
  if (!kReleaseMode) {
    debugPrint(record.format());
    if (stackTrace != null && level == LogLevel.error) {
      debugPrint('$stackTrace');
    }
  }
  _toSentry(record);
}

void _toSentry(LogRecord record) {
  // No DSN (debug runs, contributors' builds): Sentry isn't running.
  if (!Sentry.isEnabled || record.level == LogLevel.debug) return;

  final data = {
    for (final entry in record.fields.entries) entry.key: '${entry.value}',
  };
  if (record.level != LogLevel.error) {
    Sentry.addBreadcrumb(Breadcrumb(
      message: record.message,
      category: record.logger,
      level: record.level == LogLevel.warning
          ? SentryLevel.warning
          : SentryLevel.info,
      data: {
        ...data,
        if (record.error != null) 'error': redactText('${record.error}'),
      },
    ));
    return;
  }

  final fingerprint = record.fingerprint;
  final key = fingerprint?.join('|') ??
      '${record.logger}|${record.error?.runtimeType}|${record.message}';
  if (!sentryBudget.allow(key, isApiError: fingerprint?.first == 'api-error')) {
    // Over the run's budget (sentry_budget.dart): kept as context for the
    // next report instead.
    Sentry.addBreadcrumb(Breadcrumb(
      message: record.message,
      category: record.logger,
      level: SentryLevel.error,
      data: {...data, 'not_reported': 'budget'},
    ));
    return;
  }

  void scope(Scope scope) {
    scope.setTag('logger', record.logger);
    final requestId = record.fields['request_id'];
    if (requestId != null) scope.setTag('request_id', '$requestId');
    scope.setContexts('log', {'message': record.message, ...data});
    if (fingerprint != null) scope.fingerprint = fingerprint;
  }

  final error = record.error;
  if (error != null) {
    Sentry.captureException(error,
        stackTrace: record.stackTrace, withScope: scope);
  } else {
    Sentry.captureMessage(record.message,
        level: SentryLevel.error, withScope: scope);
  }
}

// Redaction: the same rules as the backend (backend/core/log/redaction.py)
// and the website (nextjs-frontend/lib/logger.ts).

const redacted = '[REDACTED]';

/// Matched against a field's name: password, refresh_token, userEmail...
final _sensitiveKey = RegExp(
  r'pass(word|wd)?|secret|token|authorization|cookie|session|api[_-]?key'
  r'|private[_-]?key|access|refresh|credential|email|phone|firstname'
  r'|lastname|birth|address',
  caseSensitive: false,
);

final _textPatterns = <(RegExp, String Function(Match))>[
  // JWTs.
  (
    RegExp(r'eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}'),
    (_) => redacted,
  ),
  // Firebase push tokens: an id, a colon, then "APA91b...".
  (RegExp(r'[A-Za-z0-9_-]{10,}:APA91[A-Za-z0-9_-]+'), (_) => redacted),
  (
    RegExp(r'\b(bearer|token|basic)\s+[A-Za-z0-9._~+/=-]{8,}',
        caseSensitive: false),
    (m) => '${m[1]} $redacted',
  ),
  (
    RegExp(
        r'''(["']?(?:password|passwd|secret|token|api[_-]?key|authorization)["']?\s*[:=]\s*["']?)([^\s"',&}]+)''',
        caseSensitive: false),
    (m) => '${m[1]}$redacted',
  ),
  (
    RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
    (_) => '[EMAIL]',
  ),
];

String redactText(String text) => _textPatterns.fold(
    text, (out, rule) => out.replaceAllMapped(rule.$1, rule.$2));

Object? redactValue(Object? value) => switch (value) {
      String() => redactText(value),
      Map() => {
          for (final entry in value.entries)
            '${entry.key}': _sensitiveKey.hasMatch('${entry.key}')
                ? redacted
                : redactValue(entry.value),
        },
      Iterable() => [for (final item in value) redactValue(item)],
      _ => value,
    };

Map<String, Object?> redactFields(Map<String, Object?> fields) =>
    redactValue(fields)! as Map<String, Object?>;

/// A new ID for one API call (X-Request-ID): 32 hex characters, the
/// backend's own format.
String newRequestId() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
