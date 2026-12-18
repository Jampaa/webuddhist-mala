import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webuddhist_mala/core/storage/storage_keys.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/data/device/demo_mala_transport.dart';
import 'package:webuddhist_mala/features/mala/presentation/widgets/mala_beads.dart';

import '../../helpers.dart';

const _beadCount = ValueKey('mala-bead-count');
const _status = ValueKey('mala-device-status');

void main() {
  late FakeMalaRemote remote;
  late DemoMalaTransport transport;

  setUp(() async {
    await openTestBoxes();
    final local = MalaLocalDataSource();
    await local.writeCatalogue('en', bundledPresets('en'));
    remote = FakeMalaRemote();
    transport = DemoMalaTransport(scanDelay: Duration.zero);
  });

  Future<void> pumpApp(WidgetTester tester, SharedPreferences prefs) async {
    await tester.pumpWidget(
      testApp(testOverrides(prefs: prefs, remote: remote, device: transport)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('pairs the mala from the app bar, then counts its presses', (
    tester,
  ) async {
    await pumpApp(
      tester,
      await testPrefs({StorageKeys.malaPlayAnimation: false}),
    );

    await tester.tap(find.byTooltip('Bluetooth mala'));
    await tester.pump(); // Opens the sheet.
    await tester.pump(); // Starts the search.
    await tester.pump(const Duration(milliseconds: 50)); // Finds the mala.
    expect(find.text(DemoMala.name), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Connect'));
    await tester.pumpAndSettle();
    expect(find.byKey(_status), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(_status)).data, 'Connected');
    expect(
      find.text('Beads from your mala count into Itipiso Chant'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    transport.mala
      ..press()
      ..press();
    await tester.pumpAndSettle();
    expect(textOf(tester, _beadCount), '2/108');

    // A tap on the phone shows on the mala.
    await tester.tap(find.byType(MalaBeads));
    await tester.pumpAndSettle();
    expect(textOf(tester, _beadCount), '3/108');
    expect(transport.mala.shown, 3);
  });

  testWidgets('beads counted while apart are offered at launch', (
    tester,
  ) async {
    // Paired before; the mala counted 5 beads since.
    transport.mala.beads = 15;
    await pumpApp(
      tester,
      await testPrefs({
        StorageKeys.malaPlayAnimation: false,
        StorageKeys.malaDeviceId: DemoMala.id,
        StorageKeys.malaDeviceName: DemoMala.name,
        StorageKeys.malaDeviceBeads: 10,
      }),
    );

    expect(find.text('Beads counted on your mala'), findsOneWidget);
    expect(
      find.text('Your mala counted 5 beads while it was not connected.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Add to Itipiso Chant'));
    await tester.pumpAndSettle();
    expect(textOf(tester, _beadCount), '5/108');
    expect(find.text('Added 5 beads from your mala'), findsOneWidget);
    expect(transport.mala.shown, 5);
  });

  testWidgets('Bluetooth mala shows in settings', (tester) async {
    await pumpApp(
      tester,
      await testPrefs({StorageKeys.malaPlayAnimation: false}),
    );
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Connect your mala'), 100);
    expect(find.text('Connect your mala'), findsOneWidget);
  });
}
