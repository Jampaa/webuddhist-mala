import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webuddhist_mala/core/constants/app_assets.dart';
import 'package:webuddhist_mala/core/storage/storage_keys.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/presentation/widgets/mala_beads.dart';
import 'package:wheel_picker/wheel_picker.dart';

import '../../helpers.dart';

const _itipiso = '665e78c3-96f0-4d5b-a6c2-84cd03c77215';
const _akshobhya = '5d3deef3-d9c3-4ea8-bbf3-5f0e3c004ced';

const _beadCount = ValueKey('mala-bead-count');
const _roundsCount = ValueKey('mala-rounds-count');

void main() {
  late SharedPreferences prefs;
  late FakeMalaRemote remote;
  late SilentSoundPlayer sound;
  late MalaLocalDataSource local;

  setUp(() async {
    await openTestBoxes();
    local = MalaLocalDataSource();
    // The catalogue saved by an earlier launch, in both languages.
    await local.writeCatalogue('en', bundledPresets('en'));
    await local.writeCatalogue('bo', bundledPresets('bo'));
    // The marquee scrolls forever while animation is on, so pumpAndSettle
    // would never settle.
    prefs = await testPrefs({StorageKeys.malaPlayAnimation: false});
    remote = FakeMalaRemote();
    sound = SilentSoundPlayer();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      testApp(testOverrides(prefs: prefs, remote: remote, sound: sound)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapBeads(WidgetTester tester, [int times = 1]) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byType(MalaBeads));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('opens on the first mantra at 0/108', (tester) async {
    await pumpApp(tester);
    expect(find.text('Itipiso Chant'), findsOneWidget);
    expect(textOf(tester, _beadCount), '0/108');
    expect(textOf(tester, _roundsCount), '0');
  });

  // iPhone SE (smallest supported) and iPhone Pro Max, in points.
  for (final (name, size) in [
    ('iPhone SE', const Size(320, 568)),
    ('iPhone Pro Max', const Size(430, 932)),
  ]) {
    testWidgets('fits on an $name in both hand layouts', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await pumpApp(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Switch hand layout'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tapping or swiping the beads counts and saves', (tester) async {
    await pumpApp(tester);
    await tapBeads(tester, 3);
    expect(textOf(tester, _beadCount), '3/108');
    expect(sound.plays, 3);

    await tester.drag(find.byType(MalaBeads), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(textOf(tester, _beadCount), '4/108');
    expect(local.read(_itipiso).total, 4);
  });

  testWidgets('a full round shows 1 round and starts again at 0', (
    tester,
  ) async {
    await local.addToTotal(_itipiso, 107);
    await pumpApp(tester);
    expect(textOf(tester, _beadCount), '107/108');
    await tapBeads(tester);
    expect(textOf(tester, _beadCount), '0/108');
    expect(textOf(tester, _roundsCount), '1');
  });

  testWidgets('the chevron moves to the next mantra with its own count', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapBeads(tester, 2);
    await tester.tap(find.byIcon(AppAssets.caretRight2).first);
    await tester.pumpAndSettle();
    expect(find.text('Buddha Akshobhya Mantra'), findsOneWidget);
    expect(textOf(tester, _beadCount), '0/108');

    await tapBeads(tester);
    expect(local.read(_akshobhya).total, 1);
    expect(local.read(_itipiso).total, 2);
  });

  testWidgets('reopening the app shows the last mantra counted on', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(AppAssets.caretRight2).first);
    await tester.pumpAndSettle();
    await tapBeads(tester, 5);

    // A new launch: new providers over the same storage.
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester);
    expect(find.text('Buddha Akshobhya Mantra'), findsOneWidget);
    expect(textOf(tester, _beadCount), '5/108');
  });

  testWidgets('the hand layout toggle mirrors the counter and is saved', (
    tester,
  ) async {
    await pumpApp(tester);
    final beads = find.byType(MalaBeads);
    expect(tester.widget<MalaBeads>(beads).mirrored, isFalse);

    await tester.tap(find.byTooltip('Switch hand layout'));
    await tester.pumpAndSettle();
    expect(tester.widget<MalaBeads>(beads).mirrored, isTrue);
    expect(prefs.getBool(StorageKeys.malaLeftHanded), isTrue);

    // Mirrored, a left-to-right swipe counts.
    await tester.drag(beads, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(textOf(tester, _beadCount), '1/108');
  });

  testWidgets('rounds done outside the app can be added', (tester) async {
    await pumpApp(tester);
    await tapBeads(tester);
    await tester.tap(find.byTooltip('Add mala round'));
    await tester.pumpAndSettle();
    expect(find.text('Add mala rounds:'), findsOneWidget);

    // Confirm does nothing at 0 rounds.
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Add mala rounds:'), findsOneWidget);

    // Each tap below the centre moves the wheel down one number.
    final below =
        tester.getCenter(find.byType(WheelPicker)) + const Offset(0, 50);
    await tester.tapAt(below);
    await tester.pumpAndSettle();
    expect(find.text('round'), findsOneWidget);
    await tester.tapAt(below);
    await tester.pumpAndSettle();
    expect(find.text('rounds'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(textOf(tester, _roundsCount), '2');
    expect(textOf(tester, _beadCount), '1/108');
    expect(local.read(_itipiso).total, 1 + 2 * 108);
  });

  testWidgets('reset in settings clears the count, keeps the all-time total', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapBeads(tester, 3);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Mala settings'), findsOneWidget);
    expect(find.text('My all-time accumulation'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Reset count'));
    await tester.pumpAndSettle();
    expect(find.text('Reset this mala?'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    // Back on the mala screen.
    expect(find.text('Mala settings'), findsNothing);
    expect(textOf(tester, _beadCount), '0/108');

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget, reason: 'all-time total kept');
  });

  testWidgets('cancelling the reset keeps the count', (tester) async {
    await pumpApp(tester);
    await tapBeads(tester, 2);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset count'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(local.read(_itipiso).total, 2);
  });

  testWidgets('the mantra language switches the catalogue to Tibetan', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(AppAssets.caretRight2).first);
    await tester.pumpAndSettle();
    await tapBeads(tester);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mantra language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('བོད་ཡིག  Tibetan'));
    await tester.pumpAndSettle();
    expect(find.text('བོད་ཡིག  Tibetan'), findsOneWidget, reason: 'row value');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Same mantra and count, Tibetan title.
    expect(find.text('མི་འཁྲུགས་པའི་གཟུངས།'), findsOneWidget);
    expect(textOf(tester, _beadCount), '1/108');
    expect(prefs.getString(StorageKeys.malaContentLanguage), 'bo');
  });

  testWidgets('settings toggles are saved', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    final soundRow = find.ancestor(
      of: find.text('Sound'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find
          .descendant(
            of: soundRow.first,
            matching: find.byType(GestureDetector),
          )
          .last,
    );
    await tester.pumpAndSettle();
    expect(prefs.getBool(StorageKeys.malaSoundEnabled), isFalse);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tapBeads(tester);
    expect(sound.plays, 0);
  });

  testWidgets('tapping a mantra line opens it in full', (tester) async {
    await pumpApp(tester);
    expect(find.byTooltip('Close'), findsNothing);
    await tester.tap(find.bySemanticsLabel(RegExp('Iti pi so')).first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Close'), findsNothing);
  });
}
