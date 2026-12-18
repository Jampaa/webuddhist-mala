import 'package:equatable/equatable.dart';

import '../../../../shared/domain/value_objects/responsive_image.dart';

/// The user's deity image and bead skin for one mantra. Null fields follow
/// the mantra's default.
///
/// WeBuddhist-app saves this on the server per signed-in user
/// (`/api/v2/users/me/mantras/{id}/appearance`). This app has no sign-in
/// yet, so it is kept on the phone, with the picked image's and skin's URLs
/// so they still show offline from the image cache.
class MantraAppearance extends Equatable {
  const MantraAppearance({
    this.deityImageId,
    this.deityImage,
    this.malaSkinId,
    this.malaSkinUrl,
  });

  final String? deityImageId;
  final ResponsiveImage? deityImage;
  final String? malaSkinId;
  final String? malaSkinUrl;

  static const none = MantraAppearance();

  MantraAppearance withDeityImage(String? id, ResponsiveImage? image) =>
      MantraAppearance(
        deityImageId: id,
        deityImage: id == null ? null : image,
        malaSkinId: malaSkinId,
        malaSkinUrl: malaSkinUrl,
      );

  MantraAppearance withMalaSkin(String? id, String? url) => MantraAppearance(
    deityImageId: deityImageId,
    deityImage: deityImage,
    malaSkinId: id,
    malaSkinUrl: id == null ? null : url,
  );

  factory MantraAppearance.fromJson(Map<String, dynamic> json) =>
      MantraAppearance(
        deityImageId: json['deity_image_id'] as String?,
        deityImage: ResponsiveImage.fromJson(json['deity_image']),
        malaSkinId: json['mala_skin_id'] as String?,
        malaSkinUrl: json['mala_skin_url'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'deity_image_id': deityImageId,
    'deity_image': deityImage?.toJson(),
    'mala_skin_id': malaSkinId,
    'mala_skin_url': malaSkinUrl,
  };

  @override
  List<Object?> get props => [
    deityImageId,
    deityImage,
    malaSkinId,
    malaSkinUrl,
  ];
}
