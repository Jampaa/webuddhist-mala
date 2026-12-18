import '../../../../shared/domain/value_objects/responsive_image.dart';
import '../../domain/entities/mantra.dart';

/// The catalogue DTOs from WeBuddhist-app's `accumulator_model.dart`. The
/// user-accumulator DTOs (create/update/detail) come with server sync.

/// `AccumulatorMetadataDTO` — `{language, name, description}`.
class AccumulatorMetadataModel {
  const AccumulatorMetadataModel({
    required this.language,
    required this.name,
    this.description,
  });

  final String language;
  final String name;
  final String? description;

  factory AccumulatorMetadataModel.fromJson(Map<String, dynamic> json) {
    return AccumulatorMetadataModel(
      language: (json['language'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      description: json['description'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'language': language,
    'name': name,
    'description': description,
  };

  AccumulatorMetadata toEntity() => AccumulatorMetadata(
    language: language,
    name: name,
    description: description,
  );
}

List<AccumulatorMetadataModel> _parseMetadata(Object? raw) {
  final list = raw is List ? raw : const [];
  return [
    for (final e in list)
      if (e is Map<String, dynamic>) AccumulatorMetadataModel.fromJson(e),
  ];
}

/// `PresetMantraDTO` — mantra content embedded in a preset.
class PresetMantraModel {
  const PresetMantraModel({
    required this.id,
    required this.mantra,
    this.title,
    this.pronunciation,
    this.audioUrl,
    this.beadImageUrl,
    this.deityImage,
  });

  final String id;
  final String mantra;
  final String? title;
  final String? pronunciation;
  final String? audioUrl;
  final String? beadImageUrl;

  /// Optional `deity_image` (`{thumbnail, medium, original}`).
  final ResponsiveImage? deityImage;

  factory PresetMantraModel.fromJson(Map<String, dynamic> json) {
    return PresetMantraModel(
      id: (json['id'] as String?) ?? '',
      mantra: (json['mantra'] as String?) ?? '',
      title: json['title'] as String?,
      pronunciation: json['pronunciation'] as String?,
      audioUrl: json['audio_url'] as String?,
      beadImageUrl: json['mala_image_url'] as String?,
      deityImage: ResponsiveImage.fromJson(json['deity_image']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'mantra': mantra,
    'title': title,
    'pronunciation': pronunciation,
    'audio_url': audioUrl,
    'mala_image_url': beadImageUrl,
    'deity_image': deityImage?.toJson(),
  };

  MantraText toEntity() => MantraText(
    id: id,
    text: mantra,
    title: title,
    pronunciation: pronunciation,
    audioUrl: audioUrl,
    beadImageUrl: beadImageUrl,
    deityImage: deityImage,
  );
}

/// A preset row of `GET /api/v2/accumulations?owner_type=platform`.
class PresetAccumulatorModel {
  const PresetAccumulatorModel({
    required this.id,
    this.targetCount,
    this.beadImageUrl,
    this.metadata = const [],
    this.mantra,
    this.lastUsedAt,
  });

  final String id;
  final int? targetCount;
  final String? beadImageUrl;
  final List<AccumulatorMetadataModel> metadata;
  final PresetMantraModel? mantra;

  /// When the signed-in user last counted on this preset. Always null here
  /// (no token); kept so the cache shape matches WeBuddhist-app's.
  final DateTime? lastUsedAt;

  factory PresetAccumulatorModel.fromJson(Map<String, dynamic> json) {
    final mantraJson = json['mantra'];
    return PresetAccumulatorModel(
      id: (json['id'] as String?) ?? '',
      targetCount: (json['target_count'] as num?)?.toInt(),
      beadImageUrl: json['mala_image_url'] as String?,
      metadata: _parseMetadata(json['metadata']),
      mantra: mantraJson is Map<String, dynamic>
          ? PresetMantraModel.fromJson(mantraJson)
          : null,
      lastUsedAt: _parseDate(json['last_used_at']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'target_count': targetCount,
    'mala_image_url': beadImageUrl,
    'metadata': metadata.map((m) => m.toJson()).toList(),
    'mantra': mantra?.toJson(),
    'last_used_at': lastUsedAt?.toIso8601String(),
  };

  Mantra toEntity() => Mantra(
    presetId: id,
    targetCount: targetCount,
    // Prefer the mantra-level bead image, as WeBuddhist-app does; fall back
    // to the accumulator-level one.
    beadImageUrl: mantra?.beadImageUrl ?? beadImageUrl,
    metadata: metadata.map((m) => m.toEntity()).toList(),
    mantra: mantra?.toEntity(),
    lastUsedAt: lastUsedAt,
  );
}

/// Wrapper for the preset list (`{accumulators, total, ...}`).
class PresetAccumulatorsResponseModel {
  const PresetAccumulatorsResponseModel({
    required this.accumulators,
    required this.total,
  });

  final List<PresetAccumulatorModel> accumulators;
  final int total;

  factory PresetAccumulatorsResponseModel.fromJson(Map<String, dynamic> json) {
    final list = json['accumulators'] is List
        ? json['accumulators'] as List
        : const [];
    return PresetAccumulatorsResponseModel(
      accumulators: [
        for (final e in list)
          if (e is Map<String, dynamic>) PresetAccumulatorModel.fromJson(e),
      ],
      total: (json['total'] as num?)?.toInt() ?? list.length,
    );
  }
}

DateTime? _parseDate(Object? v) {
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  return null;
}
