import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'package:scoreboards/core/crash_reporting.dart';
import 'package:scoreboards/core/sentry_budget.dart';

void main() {
  test('one API 5xx report per run, whatever the endpoint and status', () {
    final budget = SentryBudget();
    expect(budget.allow('api-error|GET|502', isApiError: true), isTrue);
    expect(budget.allow('api-error|GET|502', isApiError: true), isFalse);
    expect(budget.allow('api-error|POST|500', isApiError: true), isFalse);
    // Bugs still get through.
    expect(budget.allow('favorites|StateError|sync failed'), isTrue);
  });

  test('a bug is reported 3 times per run at most', () {
    final budget = SentryBudget();
    final sent = [for (var i = 0; i < 5; i++) budget.allow('bug')];
    expect(sent, [true, true, true, false, false]);
    expect(budget.allow('another bug'), isTrue);
  });

  test('a run reports so many different bugs at most', () {
    final budget = SentryBudget(issues: 2);
    expect(budget.allow('a'), isTrue);
    expect(budget.allow('b'), isTrue);
    expect(budget.allow('c'), isFalse);
    expect(budget.allow('a'), isTrue, reason: 'a known bug still counts to 3');
  });

  test('crashes nobody caught are counted by type and text', () {
    final budget = SentryBudget();
    SentryEvent crash() => SentryEvent(
        exceptions: [SentryException(type: 'RangeError', value: 'index 3')]);
    final sent = [for (var i = 0; i < 4; i++) withinBudget(crash(), budget)];
    expect(sent, [true, true, true, false]);
  });

  test('logged errors were counted when logged, not again', () {
    final budget = SentryBudget(perIssue: 1);
    final logged = SentryEvent(
      message: SentryMessage('API GET /teams/ returned 502'),
      tags: {'logger': 'api'},
    );
    expect(withinBudget(logged, budget), isTrue);
    expect(withinBudget(logged, budget), isTrue);
  });
}
