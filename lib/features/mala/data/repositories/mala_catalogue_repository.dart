import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../../core/constants/app_assets.dart';
import '../../domain/entities/mantra.dart';
import '../datasources/mala_local_datasource.dart';
import '../datasources/mala_remote_datasource.dart';
import '../models/accumulator_model.dart';

/// Where the mantra list comes from, best first:
///
/// 1. the copy saved on the phone from the last successful fetch;
/// 2. the copy bundled with the app (text only: artwork links expire, so it
///    has none), so the first launch works with no internet;
/// 3. a background fetch, which replaces the saved copy when it succeeds.
class MalaCatalogueRepository {
  MalaCatalogueRepository({
    required MalaRemoteDataSource remote,
    required MalaLocalDataSource local,
    AssetBundle? bundle,
  }) : _remote = remote,
       _local = local,
       _bundle = bundle ?? rootBundle;

  final MalaRemoteDataSource _remote;
  final MalaLocalDataSource _local;
  final AssetBundle _bundle;

  /// The catalogue saved on the phone, or null if none yet.
  List<Mantra>? cached(String language) =>
      _local.readCatalogue(language)?.map((p) => p.toEntity()).toList();

  /// Fires when [refresh] saves a new catalogue for [language].
  Stream<void> watch(String language) => _local.watchCatalogue(language);

  /// The catalogue bundled with the app (`assets/data/fallback_catalogue.json`,
  /// one `{accumulators, total}` per language).
  Future<List<Mantra>> bundled(String language) async {
    final raw = await _bundle.loadString(AppAssets.fallbackCatalogue);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final forLanguage = json[language] ?? json['en'];
    return PresetAccumulatorsResponseModel.fromJson(
      forLanguage as Map<String, dynamic>,
    ).accumulators.map((p) => p.toEntity()).toList();
  }

  /// Fetches the catalogue and saves it. An empty answer is not saved, so a
  /// server hiccup never empties the screen. Throws on network errors.
  Future<void> refresh(String language) async {
    final presets = await _remote.fetchPresets(language: language);
    if (presets.isEmpty) return;
    await _local.writeCatalogue(language, presets);
  }
}
