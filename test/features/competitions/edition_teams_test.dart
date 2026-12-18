import 'package:flutter_test/flutter_test.dart';
import 'package:scoreboards/features/competitions/competitions_providers.dart';
import 'package:scoreboards/features/teams/teams_providers.dart';
import 'package:scoreboards/shared/models/team.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/harness.dart';

void main() {
  test('sortedByName goes A to Z, ignoring case and accents', () {
    final teams = ['Union SA', 'apejes', 'Éclair', 'Dynamo', 'Aigle']
        .indexed
        .map((e) => Team.fromJson(teamJson(e.$1, e.$2)))
        .toList();

    expect(sortedByName(teams).map((t) => t.name),
        ['Aigle', 'apejes', 'Dynamo', 'Éclair', 'Union SA']);
  });

  // The API sends an edition's teams in no particular order.
  test("an edition's teams come A to Z", () async {
    final container = await testContainer(
        api: (_) async => jsonBody(200, [
              teamJson(1, 'Union SA'),
              teamJson(2, 'APEJES Academy'),
              teamJson(3, 'Cotonsport'),
            ]));

    final teams = await container.read(editionTeamsProvider(937).future);

    expect(
        teams.map((t) => t.name), ['APEJES Academy', 'Cotonsport', 'Union SA']);
  });
}
