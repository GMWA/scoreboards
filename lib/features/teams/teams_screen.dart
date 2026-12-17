import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scoreboards/core/l10n.dart';
import 'package:scoreboards/core/theme.dart';
import 'package:scoreboards/shared/models/team.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scoreboards/features/teams/teams_providers.dart';
import 'package:scoreboards/shared/widgets/async_view.dart';
import 'package:scoreboards/shared/widgets/team_card.dart';

class TeamsScreen extends ConsumerStatefulWidget {
  const TeamsScreen({super.key});

  @override
  ConsumerState<TeamsScreen> createState() => TeamsScreenState();
}

class TeamsScreenState extends ConsumerState<TeamsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshTeams() =>
      ref.refresh(teamsProvider.future).catchError((Object _) => <Team>[]);

  @override
  Widget build(BuildContext context) {
    final teams = ref.watch(teamsProvider);
    final query = _searchController.text;
    // While searching, each tab shows how many teams it found, so a team
    // that's in the other tab is easy to spot.
    String tabLabel(String label, bool national) {
      final all = teams.value;
      if (query.isEmpty || all == null) return label;
      final found = teamsByLeague(teamsMatching(all, query), national: national)
          .fold<int>(0, (n, g) => n + g.teams.length);
      return '$label ($found)';
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          elevation: 0,
          title: Text(context.l10n.navTeams,
              style: const TextStyle(color: AppColors.textPrimary)),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: context.l10n.searchTeams,
                  labelStyle: const TextStyle(color: AppColors.textSecondary),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.textSecondary),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: TabBar(
                labelColor: AppColors.coral,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.coral,
                indicatorWeight: 2,
                labelStyle: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w600, fontSize: 13),
                unselectedLabelStyle: GoogleFonts.hankenGrotesk(
                    fontWeight: FontWeight.w600, fontSize: 13),
                tabs: [
                  Tab(text: tabLabel(context.l10n.teamsTabClubs, false)),
                  Tab(text: tabLabel(context.l10n.teamsTabNational, true)),
                ],
              ),
            ),
            Expanded(
              child: AsyncView<List<Team>>(
                value: teams,
                error: () => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(context.l10n.loadError,
                          style:
                              const TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _refreshTeams,
                        child: Text(context.l10n.retry),
                      ),
                    ],
                  ),
                ),
                data: (teams) {
                  final found = teamsMatching(teams, query);
                  return TabBarView(
                    children: [
                      for (final national in [false, true])
                        _TeamsByLeague(
                          groups: teamsByLeague(found, national: national),
                          onRefresh: _refreshTeams,
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tab: the teams under a header for each league.
class _TeamsByLeague extends StatelessWidget {
  const _TeamsByLeague({required this.groups, required this.onRefresh});

  final List<({String? league, List<Team> teams})> groups;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) {
      return Center(
          child: Text(context.l10n.noTeamsFound,
              style: const TextStyle(color: AppColors.textSecondary)));
    }
    // A flat list (a header, then its teams) so ListView builds lazily.
    final rows = <Object>[
      for (final g in groups) ...[g, ...g.teams],
    ];
    return RefreshIndicator(
      color: AppColors.coral,
      backgroundColor: AppColors.surface,
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: rows.length,
        itemBuilder: (context, index) => switch (rows[index]) {
          final Team team => TeamCard(team: team),
          final ({String? league, List<Team> teams}) g => Padding(
              padding: EdgeInsets.fromLTRB(20, index == 0 ? 12 : 20, 20, 6),
              child: Text(
                '${(g.league ?? context.l10n.teamsOtherLeague).toUpperCase()}'
                '  ·  ${g.teams.length}',
                style: GoogleFonts.hankenGrotesk(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}
