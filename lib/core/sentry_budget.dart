/// How many reports one run of the app may send to Sentry.
///
/// The free plan allows about 5,000 events a month, and an event counts
/// even when Sentry groups it into an issue it already has. Without limits,
/// one backend outage (every API call answering 5xx, on every phone) would
/// use the month up, and the crashes reported after it would be dropped.
/// The backend logs its own 5xx errors with the same request ID, so one
/// report per run is enough to see the app's side of it.
///
/// What isn't sent stays in the logs: a logged error becomes a breadcrumb,
/// attached to the next report that is sent.
class SentryBudget {
  SentryBudget({
    this.apiErrors = 1,
    this.perIssue = 3,
    this.issues = 50,
  });

  /// API 5xx reports per run, whatever the endpoint.
  final int apiErrors;

  /// Reports of the same bug (same [key]) per run.
  final int perIssue;

  /// Different bugs per run; more means something is badly wrong, and the
  /// first ones already say so.
  final int issues;

  int _apiSent = 0;
  final _sent = <String, int>{};

  /// Whether a report of [key] may be sent, counting it if so.
  bool allow(String key, {bool isApiError = false}) {
    if (isApiError && _apiSent >= apiErrors) return false;
    final count = _sent[key];
    if (count == null && _sent.length >= issues) return false;
    if ((count ?? 0) >= perIssue) return false;
    _sent[key] = (count ?? 0) + 1;
    if (isApiError) _apiSent++;
    return true;
  }
}

/// The app's budget: one per run, as the counts are per run.
final sentryBudget = SentryBudget();
