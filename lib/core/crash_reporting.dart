import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'package:scoreboards/core/log.dart';
import 'package:scoreboards/core/sentry_budget.dart';

/// Injected at build time (`--dart-define=SENTRY_DSN=...`, see
/// scripts/build_*.sh) and never committed, since the project is open
/// source. Empty in debug runs and contributors' builds, which then run
/// without Sentry.
const String _sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// Set by the build scripts to `cm.scoreboards.app@<pubspec version>`, the
/// same name the debug symbols are uploaded under. Without it Sentry derives
/// the release from the build, which differs between per-ABI APKs.
const String _sentryRelease = String.fromEnvironment('SENTRY_RELEASE');

/// Runs [appRunner] with Sentry capturing uncaught Dart and Flutter errors
/// and native crashes, or just runs it when no DSN was provided.
Future<void> runWithCrashReporting(Future<void> Function() appRunner) async {
  if (_sentryDsn.isEmpty) {
    await appRunner();
    return;
  }

  await SentryFlutter.init(
    (options) {
      options.dsn = _sentryDsn;
      options.environment = kReleaseMode ? 'production' : 'development';
      if (_sentryRelease.isNotEmpty) options.release = _sentryRelease;
      // No user data (IP address, device name) and no screenshots: users
      // are anonymous, and the store privacy forms say so.
      options.sendDefaultPii = false;
      // Errors only; no performance tracing.
      options.tracesSampleRate = 0;
      // What the SDK captures by itself (exception texts, breadcrumbs) is
      // masked like the app's own logs: tokens, emails.
      options.beforeSend = (event, hint) =>
          withinBudget(event, sentryBudget) ? redactEvent(event) : null;
      options.beforeBreadcrumb = (crumb, hint) => redactBreadcrumb(crumb);
    },
    appRunner: appRunner,
  );
}

/// Whether [event] may be sent. The app's logged errors were counted when
/// logged (they carry the `logger` tag); the rest, crashes nobody caught,
/// count here, by exception type and text.
@visibleForTesting
bool withinBudget(SentryEvent event, SentryBudget budget) {
  if (event.tags?.containsKey('logger') ?? false) return true;
  final exception = event.exceptions?.firstOrNull;
  final key = exception != null
      ? 'crash|${exception.type}|${exception.value}'
      : 'crash|${event.message?.formatted}';
  return budget.allow(key);
}

@visibleForTesting
SentryEvent redactEvent(SentryEvent event) {
  for (final exception in event.exceptions ?? const <SentryException>[]) {
    final value = exception.value;
    if (value != null) exception.value = redactText(value);
  }
  final message = event.message;
  if (message != null) {
    event.message = SentryMessage(redactText(message.formatted),
        template: message.template, params: message.params);
  }
  return event;
}

@visibleForTesting
Breadcrumb? redactBreadcrumb(Breadcrumb? crumb) {
  if (crumb == null) return null;
  final message = crumb.message;
  if (message != null) crumb.message = redactText(message);
  final data = crumb.data;
  if (data != null) crumb.data = redactFields(data);
  return crumb;
}
