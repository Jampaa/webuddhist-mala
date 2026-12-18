import 'package:equatable/equatable.dart';

import '../../../../shared/domain/value_objects/responsive_image.dart';

/// One choice in the Change image grid
/// (`GET /api/v2/mantras/{mantra_id}/images` → `deity_images`).
class MalaImageOption extends Equatable {
  const MalaImageOption({
    required this.id,
    required this.image,
    this.isDefault = false,
  });

  final String id;
  final ResponsiveImage image;

  /// The mantra's own image, shown until the user picks another.
  final bool isDefault;

  @override
  List<Object?> get props => [id, image, isDefault];
}
