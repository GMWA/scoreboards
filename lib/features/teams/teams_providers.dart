import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:scoreboards/features/teams/teams_repository.dart';
import 'package:scoreboards/shared/models/team.dart';

/// Every team, for the Teams tab.
final teamsProvider = FutureProvider.autoDispose<List<Team>>(
  (ref) => ref.watch(teamsRepositoryProvider).all(),
);

final teamProvider = FutureProvider.autoDispose.family<Team, String>(
  (ref, slug) => ref.watch(teamsRepositoryProvider).bySlug(slug),
);

/// The teams whose name contains [query], ignoring case.
List<Team> teamsMatching(List<Team> teams, String query) {
  final needle = query.toLowerCase();
  return teams.where((t) => t.name.toLowerCase().contains(needle)).toList();
}

/// The leagues shown first, in this order; the others follow A to Z, and
/// teams without a league come last.
const leaguesFirst = ['MTN Elite One', 'MTN Elite Two'];

/// The clubs (or, with [national], the national teams) grouped by league,
/// each group sorted A to Z. A group's league is null for teams without one.
List<({String? league, List<Team> teams})> teamsByLeague(List<Team> teams,
    {required bool national}) {
  final groups = <String?, List<Team>>{};
  for (final t in teams) {
    if ((t.teamType == 'national') != national) continue;
    final league = (t.league ?? '').trim();
    groups.putIfAbsent(league.isEmpty ? null : league, () => []).add(t);
  }
  int rank(String? league) {
    if (league == null) return leaguesFirst.length + 1;
    final i = leaguesFirst.indexOf(league);
    return i == -1 ? leaguesFirst.length : i;
  }

  final leagues = groups.keys.toList()
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : (a ?? '').compareTo(b ?? '');
    });
  return [
    for (final league in leagues)
      (
        league: league,
        teams: groups[league]!
          ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      ),
  ];
}
