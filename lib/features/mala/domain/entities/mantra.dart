import 'package:equatable/equatable.dart';

import '../../../../shared/domain/value_objects/responsive_image.dart';

/// Standard beads in one mala round. Not exposed by the API, so it is fixed
/// here. (`target_count` on the accumulator is a separate lifetime goal.)
const int kBeadsPerRound = 108;

/// One localized rendering of an accumulator's display text
/// (`AccumulatorMetadataDTO` — `{language, name, description}`).
class AccumulatorMetadata extends Equatable {
  const AccumulatorMetadata({
    required this.language,
    required this.name,
    this.description,
  });

  final String language;
  final String name;
  final String? description;

  @override
  List<Object?> get props => [language, name, description];
}

/// The mantra content embedded in a preset (`PresetMantraDTO`). The server
/// localizes [text]/[title]/[pronunciation] by the `language` query param.
class MantraText extends Equatable {
  const MantraText({
    required this.id,
    required this.text,
    this.title,
    this.pronunciation,
    this.audioUrl,
    this.beadImageUrl,
    this.deityImage,
  });

  final String id;

  /// The mantra script itself (Devanagari for `en`, Tibetan for `bo`).
  final String text;
  final String? title;

  /// Transliteration line (e.g. "Om Mani Padme Hum").
  final String? pronunciation;
  final String? audioUrl;
  final String? beadImageUrl;

  /// Optional deity artwork shown above the mantra text.
  final ResponsiveImage? deityImage;

  @override
  List<Object?> get props => [
    id,
    text,
    title,
    pronunciation,
    audioUrl,
    beadImageUrl,
    deityImage,
  ];
}

/// A mantra the user can accumulate: a **preset accumulator**
/// (`GET /api/v2/accumulations?owner_type=platform`).
///
/// Same shape as WeBuddhist-app's `Mantra`. [presetId] namespaces the local
/// count, exactly as there.
class Mantra extends Equatable {
  const Mantra({
    required this.presetId,
    this.targetCount,
    this.beadImageUrl,
    this.metadata = const [],
    this.mantra,
    this.lastUsedAt,
  });

  final String presetId;
  final int? targetCount;

  /// Bead artwork URL (`mala_image_url`). Null falls back to the drawn bead.
  final String? beadImageUrl;
  final List<AccumulatorMetadata> metadata;

  /// Embedded mantra content (script, transliteration, artwork).
  final MantraText? mantra;

  /// When the user last counted on this preset. Orders the carousel. Not in
  /// [props], so a refresh that only moves it does not count as a change.
  final DateTime? lastUsedAt;

  String? get mantraId => mantra?.id;

  int get beadsPerRound => kBeadsPerRound;

  /// Localized display name (falls back to English, then anything, then id).
  String localizedName(String language) =>
      (_byLanguage(language) ??
              _byLanguage('en') ??
              (metadata.isNotEmpty ? metadata.first : null))
          ?.name ??
      mantra?.title ??
      presetId;

  /// Title for the header: the embedded mantra title (already localized by
  /// the catalogue's `language`), else [localizedName].
  String displayTitle(String language) {
    final title = mantra?.title;
    if (title != null && title.isNotEmpty) return title;
    return localizedName(language);
  }

  String? description(String language) =>
      (_byLanguage(language) ?? _byLanguage('en'))?.description;

  /// The large mantra script.
  String? get tibetan => mantra?.text;

  /// Deity artwork, or null when the preset has none.
  ResponsiveImage? get deityImage {
    final image = mantra?.deityImage;
    if (image == null || image.isEmpty) return null;
    return image;
  }

  /// Transliteration line (already localized server-side).
  String? transliteration(String language) => mantra?.pronunciation;

  Mantra copyWith({DateTime? lastUsedAt}) => Mantra(
    presetId: presetId,
    targetCount: targetCount,
    beadImageUrl: beadImageUrl,
    metadata: metadata,
    mantra: mantra,
    lastUsedAt: lastUsedAt ?? this.lastUsedAt,
  );

  AccumulatorMetadata? _byLanguage(String language) {
    for (final m in metadata) {
      if (m.language.toLowerCase() == language.toLowerCase()) return m;
    }
    return null;
  }

  @override
  List<Object?> get props => [
    presetId,
    targetCount,
    beadImageUrl,
    metadata,
    mantra,
  ];
}
