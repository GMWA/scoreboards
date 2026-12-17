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
                          searching: query.isNotEmpty,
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

/// One tab: the teams under a header for each league. A header folds its
/// league away: the first league starts open and the others closed, so
/// every league is in sight; while searching they all start open, so no
/// result is hidden.
class _TeamsByLeague extends StatefulWidget {
  const _TeamsByLeague({
    required this.groups,
    required this.searching,
    required this.onRefresh,
  });

  final List<({String? league, List<Team> teams})> groups;
  final bool searching;
  final Future<void> Function() onRefresh;

  @override
  State<_TeamsByLeague> createState() => _TeamsByLeagueState();
}

class _TeamsByLeagueState extends State<_TeamsByLeague> {
  /// The leagues the user opened or closed, against how they start.
  final Set<String> _toggled = {};

  @override
  void didUpdateWidget(_TeamsByLeague old) {
    super.didUpdateWidget(old);
    // Starting or clearing a search goes back to how the leagues start.
    if (old.searching != widget.searching) _toggled.clear();
  }

  bool _open(int index, String key) =>
      (widget.searching || index == 0) != _toggled.contains(key);

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    if (groups.isEmpty) {
      return Center(
          child: Text(context.l10n.noTeamsFound,
              style: const TextStyle(color: AppColors.textSecondary)));
    }
    // A flat list (a header, then its teams if open) so ListView builds
    // lazily.
    final rows = <Object>[
      for (final (i, g) in groups.indexed) ...[
        (index: i, group: g),
        if (_open(i, g.league ?? '')) ...g.teams,
      ],
    ];
    return RefreshIndicator(
      color: AppColors.coral,
      backgroundColor: AppColors.surface,
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: rows.length,
        itemBuilder: (context, index) => switch (rows[index]) {
          final Team team => TeamCard(team: team),
          (
            :final int index,
            group: final ({String? league, List<Team> teams}) g,
          ) =>
            _LeagueHeader(
              title: (g.league ?? context.l10n.teamsOtherLeague).toUpperCase(),
              count: g.teams.length,
              open: _open(index, g.league ?? ''),
              first: index == 0,
              onTap: () => setState(() {
                final key = g.league ?? '';
                if (!_toggled.remove(key)) _toggled.add(key);
              }),
            ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

/// A league's name and team count, with a chevron that turns when it opens.
class _LeagueHeader extends StatelessWidget {
  const _LeagueHeader({
    required this.title,
    required this.count,
    required this.open,
    required this.first,
    required this.onTap,
  });

  final String title;
  final int count;
  final bool open;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(8, first ? 4 : 8, 8, 0),
      child: Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$title  ·  $count',
                    style: GoogleFonts.hankenGrotesk(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                AnimatedRotation(
                  turns: open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.textSecondary, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
