import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../shared/domain/value_objects/responsive_image.dart';
import '../../data/datasources/mala_local_datasource.dart';
import '../../data/datasources/mala_remote_datasource.dart';
import '../../data/repositories/mala_catalogue_repository.dart';
import '../../domain/entities/mantra.dart';
import '../services/mala_sound_player.dart';
import 'mala_counter_notifier.dart';
import 'mala_settings_provider.dart';

// ============ Data sources ============

final malaRemoteDataSourceProvider = Provider<MalaRemoteDataSource>((ref) {
  return MalaRemoteDataSource(dio: ref.watch(dioProvider));
});

/// The Hive boxes are opened in `main()` before the first frame.
final malaLocalDataSourceProvider = Provider<MalaLocalDataSource>((ref) {
  return MalaLocalDataSource(userId: AppConfig.localUserId);
});

final malaCatalogueRepositoryProvider = Provider<MalaCatalogueRepository>((
  ref,
) {
  return MalaCatalogueRepository(
    remote: ref.watch(malaRemoteDataSourceProvider),
    local: ref.watch(malaLocalDataSourceProvider),
  );
});

// ============ Catalogue ============

/// The preset mantras in the chosen content language.
///
/// Starts from the copy saved on the phone (synchronously, so a normal
/// launch never shows a loading state), else the bundled copy, and fetches a
/// fresh one in the background each time it is built (app start, language
/// change). A fetch that succeeds is saved and shown at once; one that fails
/// (offline) changes nothing.
class MalaCatalogueNotifier extends Notifier<AsyncValue<List<Mantra>>> {
  int _generation = 0;
  String _language = kMalaContentLanguageDefault;

  @override
  AsyncValue<List<Mantra>> build() {
    final language = ref.watch(
      malaSettingsProvider.select((s) => s.contentLanguage),
    );
    final repository = ref.watch(malaCatalogueRepositoryProvider);
    _language = language;
    final generation = ++_generation;

    final subscription = repository.watch(language).listen((_) {
      if (generation != _generation) return;
      final saved = repository.cached(language);
      if (saved != null && saved.isNotEmpty) state = AsyncData(saved);
    });
    ref.onDispose(subscription.cancel);
    Future.microtask(refresh);

    final saved = repository.cached(language);
    if (saved != null && saved.isNotEmpty) return AsyncData(saved);
    unawaited(_loadBundled(repository, language, generation));
    return const AsyncLoading();
  }

  Future<void> _loadBundled(
    MalaCatalogueRepository repository,
    String language,
    int generation,
  ) async {
    try {
      final bundled = await repository.bundled(language);
      if (generation != _generation || state.hasValue) return;
      state = AsyncData(bundled);
    } catch (e, st) {
      if (generation != _generation || state.hasValue) return;
      state = AsyncError(e, st);
    }
  }

  /// Fetches the catalogue in the background. Never throws.
  Future<void> refresh() async {
    try {
      await ref.read(malaCatalogueRepositoryProvider).refresh(_language);
    } catch (_) {
      // Offline or server error: the saved catalogue stays.
    }
  }

  void retry() => ref.invalidateSelf();
}

final malaCatalogueProvider =
    NotifierProvider<MalaCatalogueNotifier, AsyncValue<List<Mantra>>>(
      MalaCatalogueNotifier.new,
    );

// ============ Bead-tap sound ============

/// Short click played on each bead count. Loaded once for the app's life.
final malaSoundPlayerProvider = Provider<MalaSoundPlayer>((ref) {
  final player = MalaSoundPlayer();
  unawaited(player.init());
  ref.onDispose(player.dispose);
  return player;
});

// ============ Per-mantra counter ============

/// One counter per preset id, kept for the app's life (beads from the
/// Bluetooth mala will count into it while another screen shows).
final malaCounterProvider =
    StateNotifierProvider.family<MalaCounterNotifier, MalaCounterState, String>(
      (ref, presetId) {
        return MalaCounterNotifier(
          presetId: presetId,
          local: ref.watch(malaLocalDataSourceProvider),
          sound: ref.watch(malaSoundPlayerProvider),
        );
      },
    );

// ============ Bead artwork ============

/// Bead artwork bytes, saved on the phone by [stableNetworkImageCacheKey]:
/// the S3 links are presigned and change on every catalogue fetch, but the
/// file behind them does not.
class MalaBeadImageCache {
  MalaBeadImageCache({
    required MalaLocalDataSource local,
    required Future<List<int>> Function(String url) download,
  }) : _local = local,
       _download = download;

  final MalaLocalDataSource _local;
  final Future<List<int>> Function(String url) _download;
  final Map<String, Uint8List> _memo = {};

  /// The saved bytes for [url]'s file, or null if never downloaded.
  Uint8List? read(String url) {
    final key = stableNetworkImageCacheKey(url);
    final memo = _memo[key];
    if (memo != null) return memo;
    final stored = _local.readBeadImage(key);
    if (stored != null) _memo[key] = stored;
    return stored;
  }

  /// Downloads and saves [url] unless already saved. Throws on failure.
  Future<Uint8List?> fetch(String url) async {
    final saved = read(url);
    if (saved != null) return saved;
    final bytes = await _download(url);
    if (bytes.isEmpty) return null;
    final key = stableNetworkImageCacheKey(url);
    final stored = Uint8List.fromList(bytes);
    _memo[key] = stored;
    await _local.writeBeadImage(key, stored);
    return stored;
  }
}

final malaBeadImageCacheProvider = Provider<MalaBeadImageCache>((ref) {
  return MalaBeadImageCache(
    local: ref.watch(malaLocalDataSourceProvider),
    download: ref.watch(malaRemoteDataSourceProvider).fetchImageBytes,
  );
});

/// Downloads one bead image. Null when the download fails, so the beads fall
/// back to the drawn bead.
final malaBeadImageBytesProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, url) async {
      try {
        return await ref.read(malaBeadImageCacheProvider).fetch(url);
      } catch (_) {
        return null;
      }
    });

/// Bead artwork for [url]: saved bytes at once when there are some (no
/// flash of the drawn bead), else the download once it lands.
Uint8List? watchBeadImageBytes(WidgetRef ref, String? url) {
  if (url == null || url.isEmpty) return null;
  final saved = ref.read(malaBeadImageCacheProvider).read(url);
  if (saved != null) return saved;
  return ref.watch(malaBeadImageBytesProvider(url)).valueOrNull;
}
