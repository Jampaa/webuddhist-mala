import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webuddhist_mala/core/storage/storage_keys.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mala_image_option.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mala_skin.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mantra.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_appearance_provider.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_providers.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_settings_provider.dart';
import 'package:webuddhist_mala/shared/domain/value_objects/responsive_image.dart';

import '../../helpers.dart';

/// Lets microtasks, the asset load and Hive's watch stream run.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMalaRemote remote;

  Future<ProviderContainer> container([
    Map<String, Object> prefs = const {},
  ]) async {
    final c = ProviderContainer(
      overrides: testOverrides(prefs: await testPrefs(prefs), remote: remote),
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() async {
    await openTestBoxes();
    remote = FakeMalaRemote();
  });

  group('catalogue', () {
    test('first launch offline: bundled mantras', () async {
      final c = await container();
      final sub = c.listen(malaCatalogueProvider, (_, _) {});
      expect(sub.read().isLoading, isTrue);
      await settle();
      final mantras = sub.read().requireValue;
      expect(mantras, hasLength(9));
      expect(mantras.first.displayTitle('en'), 'Itipiso Chant');
      expect(remote.presetFetches, 1, reason: 'it still tried the server');
    });

    test('online: the server copy is saved and shown', () async {
      final fromServer = bundledPresets('en').take(3).toList();
      remote.presets['en'] = fromServer;
      final c = await container();
      final sub = c.listen(malaCatalogueProvider, (_, _) {});
      await settle();
      expect(sub.read().requireValue, hasLength(3));
      expect(
        MalaLocalDataSource().readCatalogue('en'),
        hasLength(3),
        reason: 'saved for the next launch',
      );
    });

    test('a saved catalogue shows on the first frame', () async {
      await MalaLocalDataSource().writeCatalogue(
        'en',
        bundledPresets('en').take(2).toList(),
      );
      final c = await container();
      expect(c.read(malaCatalogueProvider).requireValue, hasLength(2));
    });

    test('changing the mantra language loads that catalogue', () async {
      final c = await container();
      final sub = c.listen(malaCatalogueProvider, (_, _) {});
      await settle();
      expect(
        sub.read().requireValue[1].displayTitle('en'),
        'Buddha Akshobhya Mantra',
      );

      await c.read(malaSettingsProvider.notifier).setContentLanguage('bo');
      await settle();
      expect(
        sub.read().requireValue[1].displayTitle('bo'),
        'མི་འཁྲུགས་པའི་གཟུངས།',
      );
      expect(remote.presetFetches, 2);
    });
  });

  group('settings', () {
    test('defaults', () async {
      final s = (await container()).read(malaSettingsProvider);
      expect(s.soundEnabled, isTrue);
      expect(s.vibrationEnabled, isTrue);
      expect(s.leftHanded, isFalse);
      expect(s.playAnimation, isTrue);
      expect(s.mantraSpeed, 1.0);
      expect(s.contentLanguage, 'en');
    });

    test('saved values are read on the first frame, speed snapped', () async {
      final s = (await container({
        StorageKeys.malaLeftHanded: true,
        StorageKeys.malaSoundEnabled: false,
        StorageKeys.malaMantraSpeed: 1.9,
        StorageKeys.malaContentLanguage: 'bo',
      })).read(malaSettingsProvider);
      expect(s.leftHanded, isTrue);
      expect(s.soundEnabled, isFalse);
      expect(s.mantraSpeed, 1.5);
      expect(s.contentLanguage, 'bo');
    });

    test('changes are saved with WeBuddhist-app keys', () async {
      final c = await container();
      final n = c.read(malaSettingsProvider.notifier);
      await n.setLeftHanded(true);
      await n.setPlayAnimation(false);
      await n.setMantraSpeed(0.75);
      await n.setContentLanguage('xx');
      final prefs = c.read(sharedPreferencesProvider);
      expect(prefs.getBool('mala_left_handed'), isTrue);
      expect(prefs.getBool('mala_play_animation'), isFalse);
      expect(prefs.getDouble('mala_mantra_speed'), 0.75);
      expect(c.read(malaSettingsProvider).contentLanguage, 'en');
    });
  });

  group('appearance', () {
    const image = MalaImageOption(
      id: 'img-2',
      image: ResponsiveImage(medium: 'https://s3/tara-2.webp?sig=old'),
    );
    const skin = MalaSkin(
      id: 'golden',
      name: 'golden',
      url: 'https://s3/golden.webp?sig=1',
    );

    test('picks are saved on the phone and read back', () async {
      var c = await container();
      final n = c.read(malaAppearanceProvider('m1').notifier);
      expect(await n.setDeityImage(image), isTrue);
      expect(await n.setMalaSkin(skin), isTrue);

      c = await container();
      final a = c.read(malaAppearanceProvider('m1'));
      expect(a.deityImageId, 'img-2');
      expect(a.deityImage, image.image);
      expect(a.malaSkinId, 'golden');
      expect(a.malaSkinUrl, skin.url);
      expect(c.read(malaAppearanceProvider('m2')).deityImageId, isNull);
    });

    test('restoring defaults clears the picks', () async {
      final c = await container();
      final n = c.read(malaAppearanceProvider('m1').notifier);
      await n.setDeityImage(image);
      await n.setDeityImage(null);
      await n.setMalaSkin(null);
      expect(c.read(malaAppearanceProvider('m1')).deityImageId, isNull);
      expect(MalaLocalDataSource().readAppearance('m1').deityImage, isNull);
    });

    test('a picked image gets fresh links once a session', () async {
      var c = await container();
      await c.read(malaAppearanceProvider('m1').notifier).setDeityImage(image);
      MalaAppearanceNotifier.resetRefreshed();

      const fresh = ResponsiveImage(medium: 'https://s3/tara-2.webp?sig=new');
      remote.images = [
        const MalaImageOption(
          id: 'img-1',
          image: ResponsiveImage(medium: 'https://s3/tara-1.webp'),
          isDefault: true,
        ),
        const MalaImageOption(id: 'img-2', image: fresh),
      ];
      c = await container();
      c.read(malaAppearanceProvider('m1'));
      await settle();
      expect(c.read(malaAppearanceProvider('m1')).deityImage, fresh);
      expect(remote.imageFetches, 1);

      c = await container();
      c.read(malaAppearanceProvider('m1'));
      await settle();
      expect(remote.imageFetches, 1, reason: 'not again this session');
    });

    test(
      'a picked image removed from the gallery goes back to default',
      () async {
        var c = await container();
        await c
            .read(malaAppearanceProvider('m1').notifier)
            .setDeityImage(image);
        MalaAppearanceNotifier.resetRefreshed();
        remote.images = const [
          MalaImageOption(
            id: 'img-1',
            image: ResponsiveImage(medium: 'https://s3/tara-1.webp'),
            isDefault: true,
          ),
        ];
        c = await container();
        c.read(malaAppearanceProvider('m1'));
        await settle();
        expect(c.read(malaAppearanceProvider('m1')).deityImageId, isNull);
      },
    );
  });

  group('bead artwork', () {
    test('downloaded once, then read from the phone under any link', () async {
      remote.imageBytes['https://s3/bodhi.webp'] = [7, 7, 7];
      final c = await container();
      final cache = c.read(malaBeadImageCacheProvider);
      expect(cache.read('https://s3/bodhi.webp?sig=1'), isNull);
      expect(await cache.fetch('https://s3/bodhi.webp?sig=1'), [7, 7, 7]);

      remote.imageBytes.clear(); // offline, and the old link has expired
      final next = await container();
      expect(
        next
            .read(malaBeadImageCacheProvider)
            .read('https://s3/bodhi.webp?sig=2'),
        [7, 7, 7],
      );
    });

    test('a failed download gives no bytes (drawn bead)', () async {
      final c = await container();
      expect(
        await c.read(malaBeadImageBytesProvider('https://s3/x.webp').future),
        isNull,
      );
    });
  });

  test('counters are kept per preset for the app\'s life', () async {
    final c = await container();
    c
        .read(malaCounterProvider('p1').notifier)
        .incrementBead(soundEnabled: false, vibrationEnabled: false);
    expect(c.read(malaCounterProvider('p1')).total, 1);
    expect(c.read(malaCounterProvider('p2')).total, 0);
    expect(const Mantra(presetId: 'p1').beadsPerRound, 108);
  });
}
