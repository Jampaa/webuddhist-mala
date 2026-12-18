import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webuddhist_mala/core/storage/storage_keys.dart';
import 'package:webuddhist_mala/features/mala/data/device/demo_mala_transport.dart';
import 'package:webuddhist_mala/features/mala/data/device/mala_device_transport.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_device_provider.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_providers.dart';

import '../../helpers.dart';

const _a = 'preset-a';
const _b = 'preset-b';

void main() {
  late SharedPreferences prefs;
  late DemoMalaTransport transport;
  late DemoMala mala;

  setUp(() async {
    await openTestBoxes();
    prefs = await testPrefs();
    transport = DemoMalaTransport(scanDelay: Duration.zero);
    mala = transport.mala;
  });

  ProviderContainer launch({List<Override> extra = const []}) {
    final container = ProviderContainer(
      overrides: [
        ...testOverrides(
          prefs: prefs,
          remote: FakeMalaRemote(),
          device: transport,
        ),
        ...extra,
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Lets streams, microtasks and zero-length timers run.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  MalaDeviceController controllerOf(ProviderContainer c) =>
      c.read(malaDeviceProvider.notifier);
  MalaDeviceState stateOf(ProviderContainer c) => c.read(malaDeviceProvider);
  int countOf(ProviderContainer c, String presetId) =>
      c.read(malaCounterProvider(presetId)).total;

  /// Launches with mantra A on screen and pairs the demo mala.
  Future<ProviderContainer> launchPaired() async {
    final c = launch();
    controllerOf(c).setTarget(_a, 'Mantra A');
    controllerOf(c).search();
    await settle();
    final found = stateOf(c).found;
    expect(found.map((m) => m.id), [DemoMala.id]);
    expect(await controllerOf(c).connectTo(found.single), isTrue);
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.connected);
    return c;
  }

  test('pairs the mala found nearby and saves it', () async {
    final c = await launchPaired();
    expect(stateOf(c).saved?.name, DemoMala.name);
    expect(stateOf(c).firmware, DemoMala.firmware);
    expect(prefs.getString(StorageKeys.malaDeviceId), DemoMala.id);
    expect(prefs.getString(StorageKeys.malaDeviceName), DemoMala.name);
  });

  test('a search that finds nothing ends', () async {
    mala.inReach = false;
    final c = launch(
      extra: [
        malaDeviceProvider.overrideWith(
          (ref) => MalaDeviceController(
            ref: ref,
            transport: transport,
            prefs: prefs,
            searchTime: const Duration(milliseconds: 20),
          ),
        ),
      ],
    );
    controllerOf(c).search();
    await settle();
    expect(stateOf(c).searching, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(stateOf(c).searching, isFalse);
    expect(stateOf(c).searched, isTrue);
    expect(stateOf(c).found, isEmpty);
  });

  test('presses on the mala count into the mantra on screen', () async {
    final c = await launchPaired();
    mala
      ..press()
      ..press()
      ..press();
    await settle();
    expect(countOf(c, _a), 3);
    expect(c.read(malaCounterProvider(_a)).allTimeTotal, 3);
    expect(mala.shown, 3);
  });

  test("the mala's screen shows the phone's count", () async {
    final c = launch();
    c.read(malaCounterProvider(_a).notifier).addCount(250);
    controllerOf(c).setTarget(_a, 'Mantra A');
    controllerOf(c).search();
    await settle();
    await controllerOf(c).connectTo(stateOf(c).found.single);
    await settle();
    expect(mala.shown, 250);

    // Taps on the phone.
    final counter = c.read(malaCounterProvider(_a).notifier);
    counter.incrementBead(soundEnabled: false, vibrationEnabled: false);
    counter.incrementBead(soundEnabled: false, vibrationEnabled: false);
    await settle();
    expect(mala.shown, 252);
  });

  test('switching mantra moves where the beads go', () async {
    final c = await launchPaired();
    mala.press();
    await settle();
    controllerOf(c).setTarget(_b, 'Mantra B');
    await settle();
    expect(mala.shown, 0); // B's count.
    mala
      ..press()
      ..press();
    await settle();
    expect(countOf(c, _a), 1);
    expect(countOf(c, _b), 2);
    expect(mala.shown, 2);
  });

  test(
    'holding the button resets the mantra and keeps its all-time total',
    () async {
      final c = await launchPaired();
      for (var i = 0; i < 5; i++) {
        mala.press();
      }
      await settle();
      mala.holdToReset();
      await settle();
      expect(countOf(c, _a), 0);
      expect(c.read(malaCounterProvider(_a)).allTimeTotal, 5);
      expect(mala.shown, 0);
    },
  );

  test('beads counted while disconnected are offered, then added', () async {
    final c = await launchPaired();
    await controllerOf(c).disconnect();
    expect(stateOf(c).link, MalaLinkStatus.paused);
    expect(prefs.getBool(StorageKeys.malaDevicePaused), isTrue);

    for (var i = 0; i < 4; i++) {
      mala.press();
    }
    await settle();
    expect(countOf(c, _a), 0);

    controllerOf(c).reconnect();
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.connected);
    expect(stateOf(c).offlineBeads, 4);
    expect(prefs.getInt(StorageKeys.malaDeviceOfflineBeads), 4);
    expect(countOf(c, _a), 0); // Not before the user says so.

    expect(controllerOf(c).resolveOfflineBeads(add: true, count: 4), 4);
    await settle();
    expect(countOf(c, _a), 4);
    expect(stateOf(c).offlineBeads, 0);
    expect(prefs.getInt(StorageKeys.malaDeviceOfflineBeads), isNull);
    expect(mala.shown, 4);
  });

  test('discarded offline beads are not counted', () async {
    final c = await launchPaired();
    await controllerOf(c).disconnect();
    mala
      ..press()
      ..press();
    controllerOf(c).reconnect();
    await settle();
    expect(stateOf(c).offlineBeads, 2);
    expect(controllerOf(c).resolveOfflineBeads(add: false, count: 2), 0);
    expect(countOf(c, _a), 0);
    expect(stateOf(c).offlineBeads, 0);
  });

  test('reconnects by itself when the link drops', () async {
    final c = await launchPaired();
    mala.dropLink();
    mala
      ..press()
      ..press();
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.connected);
    expect(stateOf(c).offlineBeads, 2);
    // Live presses count again.
    mala.press();
    await settle();
    expect(countOf(c, _a), 1);
  });

  test('a saved mala reconnects at launch', () async {
    final first = await launchPaired();
    mala.press();
    await settle();
    expect(countOf(first, _a), 1);
    first.dispose();
    expect(mala.connected, isFalse);

    // Pressed while the app was closed.
    mala
      ..press()
      ..press();

    final c = launch();
    controllerOf(c).setTarget(_a, 'Mantra A');
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.connected);
    expect(stateOf(c).offlineBeads, 2);
    expect(countOf(c, _a), 1);
  });

  test('a mala disconnected by the user stays so after a relaunch', () async {
    final first = await launchPaired();
    await controllerOf(first).disconnect();
    first.dispose();

    final c = launch();
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.paused);
    expect(mala.connected, isFalse);
  });

  test('a mala whose count went back (re-flashed) is counted afresh', () async {
    final c = await launchPaired();
    mala
      ..press()
      ..press();
    await settle();
    await controllerOf(c).disconnect();
    mala
      ..beads = 0
      ..shown = 0;
    controllerOf(c).reconnect();
    await settle();
    expect(stateOf(c).offlineBeads, 0);
    mala.press();
    await settle();
    expect(countOf(c, _a), 3);
  });

  test('Bluetooth off drops the link; on again reconnects', () async {
    final c = await launchPaired();
    transport.setBluetooth(MalaBluetoothAvailability.off);
    await settle();
    expect(stateOf(c).bluetooth, MalaBluetoothAvailability.off);
    expect(stateOf(c).isConnected, isFalse);

    transport.setBluetooth(MalaBluetoothAvailability.on);
    await settle();
    expect(stateOf(c).link, MalaLinkStatus.connected);
  });

  test('find my mala reaches the mala', () async {
    final c = await launchPaired();
    expect(await controllerOf(c).findMala(), isTrue);
    expect(mala.findRequests, 1);
  });

  test('forget unpairs it and leaves the counts', () async {
    final c = await launchPaired();
    mala.press();
    await settle();
    await controllerOf(c).forget();
    expect(stateOf(c).saved, isNull);
    expect(stateOf(c).link, MalaLinkStatus.none);
    expect(mala.connected, isFalse);
    expect(prefs.getString(StorageKeys.malaDeviceId), isNull);
    expect(prefs.getInt(StorageKeys.malaDeviceBeads), isNull);
    expect(countOf(c, _a), 1);
  });

  test('beads before any mantra is on screen wait for one', () async {
    final c = launch();
    controllerOf(c).search();
    await settle();
    await controllerOf(c).connectTo(stateOf(c).found.single);
    await settle();
    mala.press();
    await settle();
    controllerOf(c).setTarget(_a, 'Mantra A');
    expect(countOf(c, _a), 1);
  });
}
