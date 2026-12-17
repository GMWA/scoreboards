import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:scoreboards/core/app_shell.dart';
import 'package:scoreboards/core/router.dart';
import 'package:scoreboards/l10n/app_localizations.dart';

void main() {
  // A narrow phone with a large system font: the selected tab's label
  // ("Réglages") used to wrap onto a second line.
  testWidgets('nav labels stay on one line on a narrow phone with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final router = GoRouter(
      initialLocation: Routes.settings,
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(body: child),
          routes: [
            for (final path in [
              Routes.scores,
              Routes.competitions,
              Routes.teams,
              Routes.blogs,
              Routes.settings,
            ])
              GoRoute(path: path, builder: (_, __) => const SizedBox()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final label in ['Scores', 'Ligues', 'Équipes', 'Blogs', 'Réglages']) {
      final rect = tester.getRect(find.text(label));
      expect(rect.width, lessThanOrEqualTo(320 / 5), reason: label);
      // One line of 10.5 px text at 1.3x is about 18 px; two would be 36.
      expect(rect.height, lessThan(24), reason: label);
    }
  });
}
