import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'language_setting_test.dart' show pumpSettings;

void main() {
  // "About" used to say "Version 1.0.0" whatever the installed version.
  testWidgets('About shows the installed version and build', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Scoreboards',
      packageName: 'cm.scoreboards.app',
      version: '1.0.13',
      buildNumber: '14',
      buildSignature: '',
    );

    await pumpSettings(tester);

    expect(find.text('Version 1.0.13 (14)'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsNothing);
  });
}
