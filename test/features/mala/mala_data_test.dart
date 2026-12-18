import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/data/models/accumulator_model.dart';
import 'package:webuddhist_mala/features/mala/data/repositories/mala_catalogue_repository.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mantra_appearance.dart';
import 'package:webuddhist_mala/shared/domain/value_objects/responsive_image.dart';

import '../../helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MalaLocalDataSource local;
  late FakeMalaRemote remote;
  late MalaCatalogueRepository repository;

  setUp(() async {
    await openTestBoxes();
    local = MalaLocalDataSource();
    remote = FakeMalaRemote();
    repository = MalaCatalogueRepository(
      remote: remote,
      local: local,
      bundle: rootBundle,
    );
  });

  group('bundled catalogue', () {
    test('has the 9 mantras in English and Tibetan, same presets', () async {
      final en = await repository.bundled('en');
      final bo = await repository.bundled('bo');
      expect(en, hasLength(9));
      expect(bo, hasLength(9));
      expect(
        [for (final m in bo) m.presetId],
        [for (final m in en) m.presetId],
      );
      for (final m in en) {
        expect(m.mantraId, isNotNull);
        expect(m.tibetan, isNotEmpty);
        expect(m.displayTitle('en'), isNotEmpty);
      }
      expect(en.first.displayTitle('en'), 'Itipiso Chant');
      expect(bo[1].displayTitle('bo'), 'མི་འཁྲུགས་པའི་གཟུངས།');
    });

    test('an unknown language falls back to English', () async {
      final zh = await repository.bundled('zh');
      expect(zh.first.displayTitle('zh'), 'Itipiso Chant');
    });
  });

  group('catalogue cache', () {
    test('nothing is cached on a fresh install', () {
      expect(repository.cached('en'), isNull);
    });

    test(
      'a refresh is saved per language and survives a JSON round trip',
      () async {
        remote.presets['en'] = bundledPresets('en');
        await repository.refresh('en');
        final cached = repository.cached('en')!;
        expect(cached, hasLength(9));
        expect(cached, await repository.bundled('en'));
        expect(repository.cached('bo'), isNull);
      },
    );

    test('an empty answer does not replace the saved catalogue', () async {
      remote.presets['en'] = bundledPresets('en');
      await repository.refresh('en');
      remote.presets['en'] = [];
      await repository.refresh('en');
      expect(repository.cached('en'), hasLength(9));
    });

    test('a failed refresh throws and keeps the saved catalogue', () async {
      remote.presets['en'] = bundledPresets('en');
      await repository.refresh('en');
      remote.presets.remove('en');
      await expectLater(repository.refresh('en'), throwsException);
      expect(repository.cached('en'), hasLength(9));
    });
  });

  group('server JSON', () {
    test('a live catalogue row maps to a mantra with artwork', () {
      final model = PresetAccumulatorModel.fromJson({
        'id': 'preset-1',
        'target_count': 108,
        'mala_image_url': 'https://s3/acc-bead.webp?sig=1',
        'metadata': [
          {'language': 'EN', 'name': 'Green Tara', 'description': null},
        ],
        'mantra': {
          'id': 'mantra-1',
          'mantra': 'ॐ तारे',
          'title': 'Green Tara',
          'pronunciation': 'Om Tare',
          'mala_image_url': 'https://s3/bead.webp?sig=1',
          'deity_image': {
            'thumbnail': 'https://s3/t.webp?sig=1',
            'medium': 'https://s3/m.webp?sig=1',
            'original': 'https://s3/o.webp?sig=1',
          },
        },
        'last_used_at': null,
      });
      final mantra = model.toEntity();
      expect(mantra.presetId, 'preset-1');
      expect(mantra.mantraId, 'mantra-1');
      // The mantra-level bead wins over the accumulator-level one.
      expect(mantra.beadImageUrl, 'https://s3/bead.webp?sig=1');
      expect(mantra.deityImage!.large, 'https://s3/m.webp?sig=1');
      expect(mantra.transliteration('en'), 'Om Tare');
      expect(mantra.localizedName('en'), 'Green Tara');
    });

    test('stable cache key drops the presigned query', () {
      expect(
        stableNetworkImageCacheKey('https://s3/x/bead.webp?X-Amz-Signature=1'),
        'https://s3/x/bead.webp',
      );
    });
  });

  group('appearance and bead images', () {
    test('a pick is saved per mantra; clearing both forgets it', () async {
      const picked = MantraAppearance(
        deityImageId: 'img-2',
        deityImage: ResponsiveImage(medium: 'https://s3/m.webp'),
        malaSkinId: 'skin-1',
        malaSkinUrl: 'https://s3/gold.webp',
      );
      await local.writeAppearance('mantra-1', picked);
      expect(local.readAppearance('mantra-1'), picked);
      expect(local.readAppearance('mantra-2'), MantraAppearance.none);

      await local.writeAppearance(
        'mantra-1',
        picked.withDeityImage(null, null).withMalaSkin(null, null),
      );
      expect(local.readAppearance('mantra-1'), MantraAppearance.none);
    });

    test('bead bytes round-trip', () async {
      await local.writeBeadImage('https://s3/gold.webp', [1, 2, 3]);
      expect(local.readBeadImage('https://s3/gold.webp'), [1, 2, 3]);
      expect(local.readBeadImage('https://s3/other.webp'), isNull);
    });
  });
}
