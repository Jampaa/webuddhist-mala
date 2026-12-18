import 'package:flutter_test/flutter_test.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_counter_notifier.dart';

import '../../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MalaLocalDataSource local;
  late SilentSoundPlayer sound;

  MalaCounterNotifier counter([String presetId = 'p1']) =>
      MalaCounterNotifier(presetId: presetId, local: local, sound: sound);

  int tap(MalaCounterNotifier c, {bool sound = true}) =>
      c.incrementBead(soundEnabled: sound, vibrationEnabled: false);

  setUp(() async {
    await openTestBoxes();
    local = MalaLocalDataSource();
    sound = SilentSoundPlayer();
  });

  test('starts at zero and counts one bead per tap', () {
    final c = counter();
    expect(c.state.total, 0);
    expect(tap(c), 1);
    expect(tap(c), 2);
    expect(c.state.beadInRound, 2);
    expect(c.state.rounds, 0);
  });

  test('every bead is saved at once and read back by a new counter', () {
    final c = counter();
    for (var i = 0; i < 5; i++) {
      tap(c);
    }
    expect(local.read('p1').total, 5);
    expect(counter().state.total, 5);
  });

  test('the 108th bead completes a round', () {
    final c = counter();
    for (var i = 0; i < 107; i++) {
      tap(c);
    }
    expect(c.state.rounds, 0);
    expect(c.state.beadInRound, 107);
    tap(c);
    expect(c.state.rounds, 1);
    expect(c.state.beadInRound, 0);
  });

  test('counts are kept per mantra', () {
    final a = counter('a');
    final b = counter('b');
    tap(a);
    tap(a);
    tap(b);
    expect(local.read('a').total, 2);
    expect(local.read('b').total, 1);
  });

  test('plays the click only when sound is on', () {
    final c = counter();
    tap(c);
    tap(c, sound: false);
    expect(sound.plays, 1);
  });

  test('added rounds count 108 beads each; zero is ignored', () {
    final c = counter();
    tap(c);
    expect(c.addRounds(0), isFalse);
    expect(c.addRounds(3), isTrue);
    expect(c.state.total, 1 + 3 * 108);
    expect(c.state.rounds, 3);
    expect(c.state.beadInRound, 1);
    expect(local.read('p1').total, 1 + 3 * 108);
  });

  test('reset goes back to zero but keeps the all-time count', () async {
    final c = counter();
    c.addRounds(2);
    tap(c);
    expect(await c.resetCount(), isTrue);
    expect(c.state.total, 0);
    expect(c.state.allTimeTotal, 217);
    expect(local.read('p1').total, 0);
    expect(local.read('p1').lifetimeTotal, 217);

    tap(c);
    expect(c.state.total, 1);
    expect(c.state.allTimeTotal, 218);
    expect(counter().state.allTimeTotal, 218);
  });

  test('counts stay ahead of the server, ready for a later sign-in', () {
    final c = counter();
    tap(c);
    final stored = local.read('p1');
    expect(stored.isDirty, isTrue);
    expect(stored.syncedTotal, 0);
  });
}
