import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scoreboards/features/teams/teams_providers.dart';
import 'package:scoreboards/features/teams/teams_screen.dart';
import 'package:scoreboards/shared/models/team.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/harness.dart';

Map<String, dynamic> _team(int id, String name, String type, String? league) =>
    {...teamJson(id, name), 'team_type': type, 'league': league};

final _teams = [
  _team(1, 'Victoria United', 'club', 'MTN Elite Two'),
  _team(2, 'Coton Sport', 'club', 'MTN Elite One'),
  _team(3, 'Bamboutos', 'club', 'MTN Elite One'),
  _team(4, 'Louves Minproff', 'club', 'Guinness Super League'),
  _team(5, 'Academy FC', 'club', null),
  _team(6, 'Cameroun', 'national', 'AFCON'),
  _team(7, 'Cameroun W', 'national', 'WAFCON'),
  _team(8, 'Algerie', 'national', 'AFCON'),
];

void main() {
  group('teamsByLeague', () {
    final teams = _teams.map(Team.fromJson).toList();

    test(
        'groups clubs by league: Elite One, Elite Two, others A to Z, then none',
        () {
      final groups = teamsByLeague(teams, national: false);

      expect(groups.map((g) => g.league), [
        'MTN Elite One',
        'MTN Elite Two',
        'Guinness Super League',
        null,
      ]);
      expect(
          groups.first.teams.map((t) => t.name), ['Bamboutos', 'Coton Sport']);
    });

    test('keeps national teams apart from clubs', () {
      final groups = teamsByLeague(teams, national: true);

      expect(groups.map((g) => g.league), ['AFCON', 'WAFCON']);
      expect(groups.first.teams.map((t) => t.name), ['Algerie', 'Cameroun']);
    });
  });

  testWidgets('shows clubs by league first, national teams in their own tab',
      (tester) async {
    await pumpScreen(tester, const TeamsScreen(),
        api: (_) async => jsonBody(200, {'next': null, 'results': _teams}));

    expect(find.text('MTN ELITE ONE  ·  2'), findsOneWidget);
    expect(find.text('Coton Sport'), findsOneWidget);
    expect(find.text('Algerie'), findsNothing);

    await tester.tap(find.text('National teams'));
    await tester.pumpAndSettle();

    expect(find.text('AFCON  ·  2'), findsOneWidget);
    expect(find.text('Algerie'), findsOneWidget);
    expect(find.text('Coton Sport'), findsNothing);
  });

  testWidgets('while searching, each tab shows how many teams it found',
      (tester) async {
    await pumpScreen(tester, const TeamsScreen(),
        api: (_) async => jsonBody(200, {'next': null, 'results': _teams}));

    await tester.enterText(find.byType(TextField), 'camer');
    await tester.pumpAndSettle();

    expect(find.text('Clubs (0)'), findsOneWidget);
    expect(find.text('National teams (2)'), findsOneWidget);
    expect(find.text('No teams found.'), findsOneWidget);
  });

  testWidgets('only the first league starts open; a header folds its league',
      (tester) async {
    await pumpScreen(tester, const TeamsScreen(),
        api: (_) async => jsonBody(200, {'next': null, 'results': _teams}));

    expect(find.text('Coton Sport'), findsOneWidget);
    expect(find.text('MTN ELITE TWO  ·  1'), findsOneWidget);
    expect(find.text('Victoria United'), findsNothing);

    await tester.tap(find.text('MTN ELITE TWO  ·  1'));
    await tester.pumpAndSettle();
    expect(find.text('Victoria United'), findsOneWidget);

    await tester.tap(find.text('MTN ELITE ONE  ·  2'));
    await tester.pumpAndSettle();
    expect(find.text('Coton Sport'), findsNothing);
  });

  testWidgets('while searching, every league is open', (tester) async {
    await pumpScreen(tester, const TeamsScreen(),
        api: (_) async => jsonBody(200, {'next': null, 'results': _teams}));

    await tester.enterText(find.byType(TextField), 'i');
    await tester.pumpAndSettle();

    expect(find.text('Victoria United'), findsOneWidget);
    expect(find.text('Louves Minproff'), findsOneWidget);
  });
}
