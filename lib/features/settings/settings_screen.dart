import 'package:flutter/material.dart';
import 'package:scoreboards/core/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scoreboards/core/providers.dart';
import 'package:scoreboards/core/router.dart';
import 'package:scoreboards/core/settings/locale_controller.dart';
import 'package:scoreboards/features/favorites/favorite_item.dart';
import 'package:scoreboards/features/settings/app_version.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:scoreboards/core/theme.dart';
import 'package:scoreboards/core/config.dart';
import 'package:scoreboards/features/favorites/favorites_controller.dart';
import 'package:scoreboards/core/notifications/push_service.dart';

/// Temporarily off until there's an actual account system to back it —
/// the profile card, account settings, and sign out are kept in place
/// (not deleted) so they're ready to flip back on once sign-in ships.
const bool kEnableAccountSettings = false;

/// Off while the app is dark-only: the toggle would change nothing.
const bool kEnableThemeSetting = false;

/// Settings screen, matching the "Scoreboards mobile" v2 design: profile
/// card, account settings list, preference toggles, sign out.
///
/// "Favorite Teams" / "Favorite Competitions" open the real management
/// screens backed by [favoritesProvider]. "Match Notifications" turns push
/// notifications on or off ([PushService]); it's hidden when push isn't set
/// up. The dark mode toggle is built but hidden behind the flag above.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _kDarkMode = 'dark_mode';

  bool _notifMaster = false;
  bool _darkMode = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
  }

  Future<void> _loadNotificationPrefs() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final notificationsOn = await ref.read(pushServiceProvider).isEnabled();
    if (!mounted) return;
    setState(() {
      _notifMaster = notificationsOn;
      _darkMode = prefs.getBool(_kDarkMode) ?? true;
    });
  }

  Future<void> _openAbout() async {
    final opened = await launchUrl(AppConfig.website.resolve('/about'),
        mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.aboutOpenFailed)),
      );
    }
  }

  /// Turning notifications on asks for the OS permission first; if it's
  /// denied the toggle stays off rather than promising alerts that can't
  /// be shown.
  Future<void> _setNotificationsEnabled(bool enabled) async {
    if (await ref.read(pushServiceProvider).setEnabled(enabled) != enabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.allowNotifications),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _notifMaster = enabled);
  }

  /// "Français", "English", or "Phone language" while it follows the phone.
  String _languageName(BuildContext context, Locale? locale) =>
      switch (locale?.languageCode) {
        'fr' => 'Français',
        'en' => 'English',
        _ => context.l10n.languagePhone,
      };

  Future<void> _chooseLanguage() async {
    final current = ref.read(localeControllerProvider)?.languageCode;
    // Language names stay in their own language, so they can be found
    // whatever the app is showing.
    final options = [
      (null, context.l10n.languagePhone),
      ('fr', 'Français'),
      ('en', 'English'),
    ];
    final chosen = await showModalBottomSheet<(String?,)>(
      context: context,
      // Over the bottom navigation bar, not under it.
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (code, name) in options)
              ListTile(
                title: Text(
                  name,
                  style: GoogleFonts.hankenGrotesk(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: code == current
                    ? const Icon(Icons.check, color: AppColors.coral)
                    : null,
                onTap: () => Navigator.pop(sheetContext, (code,)),
              ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    final (code,) = chosen;
    await ref
        .read(localeControllerProvider.notifier)
        .set(code == null ? null : Locale(code));
  }

  Future<void> _setPref(String key, bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      // bottom: false — AppShell's bottom nav bar already reserves the
      // device's bottom safe inset.
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kEnableAccountSettings) ...[
                _buildProfileCard(),
                const SizedBox(height: 22),
                _sectionLabel('ACCOUNT SETTINGS'),
                const SizedBox(height: 10),
                _buildGroup([
                  _SettingsRow(
                    icon: Icons.person_outline,
                    iconColor: AppColors.coral,
                    title: 'Personal Information',
                    subtitle: 'Update name, email, phone',
                    onTap: () {},
                  ),
                  _SettingsRow(
                    icon: Icons.shield_outlined,
                    iconColor: AppColors.coral,
                    title: 'Security & Password',
                    subtitle: '2FA, active sessions',
                    onTap: () {},
                    showDivider: false,
                  ),
                ]),
                const SizedBox(height: 22),
              ],
              _sectionLabel(context.l10n.preferences),
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final favorites = ref.watch(favoritesProvider);
                  final teamCount = favorites.teams.length;
                  final compCount = favorites.competitions.length;
                  return _buildGroup([
                    _SettingsRow(
                      icon: Icons.star_border,
                      iconColor: AppColors.textPrimary,
                      title: context.l10n.favoriteTeams,
                      subtitle: teamCount == 0
                          ? context.l10n.manageFollowedTeams
                          : context.l10n.followedCount(teamCount),
                      onTap: () => context.push(Routes.favorites(FavoriteKind.team)),
                    ),
                    _SettingsRow(
                      icon: Icons.emoji_events_outlined,
                      iconColor: AppColors.textPrimary,
                      title: context.l10n.favoriteCompetitions,
                      subtitle: compCount == 0
                          ? context.l10n.manageFollowedCompetitions
                          : context.l10n.followedCount(compCount),
                      onTap: () =>
                          context.push(Routes.favorites(FavoriteKind.competition)),
                    ),
                    if (kEnableThemeSetting)
                      _SettingsRow(
                        icon: _darkMode
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                        iconColor: AppColors.textPrimary,
                        title: 'Dark Mode',
                        subtitle: _darkMode ? 'On' : 'Off',
                        trailing: _ToggleSwitch(
                          value: _darkMode,
                          onChanged: (v) {
                            setState(() => _darkMode = v);
                            _setPref(_kDarkMode, v);
                          },
                        ),
                      ),
                    _SettingsRow(
                      icon: Icons.public,
                      iconColor: AppColors.textPrimary,
                      title: context.l10n.language,
                      subtitle: _languageName(
                          context, ref.watch(localeControllerProvider)),
                      onTap: _chooseLanguage,
                    ),
                    _SettingsRow(
                      icon: Icons.info_outline,
                      iconColor: AppColors.textPrimary,
                      title: context.l10n.about,
                      // Empty for the moment it takes to read the version.
                      subtitle: context.l10n
                          .appVersion(ref.watch(appVersionProvider).value ?? ''),
                      onTap: _openAbout,
                      showDivider: false,
                    ),
                  ]);
                },
              ),
              if (ref.watch(pushServiceProvider).isAvailable) ...[
                const SizedBox(height: 22),
                _sectionLabel(context.l10n.notificationsSection),
                const SizedBox(height: 10),
                _buildGroup([
                  _SettingsRow(
                    icon: Icons.notifications_none,
                    iconColor: AppColors.mint,
                    title: context.l10n.matchNotifications,
                    subtitle: context.l10n.matchNotificationsSubtitle,
                    showDivider: false,
                    trailing: _ToggleSwitch(
                      value: _notifMaster,
                      onChanged: _setNotificationsEnabled,
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    context.l10n.matchNotificationsHint,
                    style: GoogleFonts.hankenGrotesk(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
              if (kEnableAccountSettings) ...[
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () {},
                    child: Text(
                      'Sign Out',
                      style: GoogleFonts.hankenGrotesk(
                        color: AppColors.coral,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.coral, width: 2),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2A3138), Color(0xFF161A1E)],
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              'AW',
              style: GoogleFonts.spaceGrotesk(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 26,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Alex',
            style: GoogleFonts.spaceGrotesk(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'manager@scoreboards.cm',
            style: GoogleFonts.hankenGrotesk(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {},
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 11),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: Text(
              'Edit Profile',
              style: GoogleFonts.hankenGrotesk(
                  fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: GoogleFonts.hankenGrotesk(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildGroup(List<_SettingsRow> rows) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: rows),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showDivider;

  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: AppColors.divider))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: iconColor, size: 19),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.hankenGrotesk(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.hankenGrotesk(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              const Icon(Icons.chevron_right,
                  color: AppColors.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ToggleSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 46,
        height: 27,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: value ? AppColors.toggleOn : AppColors.toggleOff,
          borderRadius: BorderRadius.circular(14),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
                color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}
