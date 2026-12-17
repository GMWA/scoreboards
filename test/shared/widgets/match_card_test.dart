import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:scoreboards/l10n/app_localizations.dart';
import 'package:scoreboards/shared/models/match.dart';
import 'package:scoreboards/shared/utils.dart';
import 'package:scoreboards/shared/widgets/match_card.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/harness.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => Intl.defaultLocale = null);

  group('matchDay', () {
    final now = DateTime(2026, 12, 17);

    test('gives the weekday and day, in the app language', () {
      Intl.defaultLocale = 'fr';
      expect(matchDay(DateTime(2026, 12, 19), now: now), 'sam. 19 déc.');
      Intl.defaultLocale = 'en';
      expect(matchDay(DateTime(2026, 12, 19), now: now), 'Sat, Dec 19');
    });

    test('adds the year when it is not this year', () {
      Intl.defaultLocale = 'fr';
      expect(matchDay(DateTime(2027, 3, 20), now: now), 'sam. 20 mars 2027');
    });
  });

  // A match months away showed only its kick-off time, so it looked like it
  // was today.
  final later = MatchBase.fromJson(
      matchJson(1, kickoff: DateTime(DateTime.now().year, 3, 20, 15, 30)));

  Future<void> pumpCard(WidgetTester tester, MatchCard card) =>
      pumpWithProviders(
          tester,
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: SingleChildScrollView(child: card)),
          ));

  testWidgets('shows the day when asked to', (tester) async {
    Intl.defaultLocale = 'en';
    await pumpCard(tester, MatchCard(match: later, showDate: true));

    expect(find.text(matchDay(later.date).toUpperCase()), findsOneWidget);
    // The kick-off time once, in the middle of the card.
    expect(find.text('15:30'), findsOneWidget);
  });

  testWidgets('leaves the day out by default (the Scores page shows it)',
      (tester) async {
    Intl.defaultLocale = 'en';
    await pumpCard(tester, MatchCard(match: later));

    expect(
        find.textContaining(matchDay(later.date).toUpperCase()), findsNothing);
  });
}
