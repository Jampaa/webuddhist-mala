import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../shared/domain/value_objects/responsive_image.dart';

/// Network artwork that picks the thumbnail, medium or original size for its
/// layout width, like WeBuddhist-app's `ResponsiveCoverImage`.
///
/// Files are cached on disk by [stableNetworkImageCacheKey] (the URL without
/// its presigned query), so an image seen once still shows offline and after
/// its link has expired.
class ResponsiveCoverImage extends StatelessWidget {
  const ResponsiveCoverImage({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final ResponsiveImage? image;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  static const double _thumbnailMaxPhysicalPx = 400;
  static const double _mediumMaxPhysicalPx = 1200;

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    if (image == null || image.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final physical = width * MediaQuery.devicePixelRatioOf(context);
        final url = physical <= _thumbnailMaxPhysicalPx
            ? image.small
            : physical <= _mediumMaxPhysicalPx
            ? image.large
            : (image.original ?? image.large);
        if (url == null) return const SizedBox.shrink();
        final picture = CachedNetworkImage(
          imageUrl: url,
          cacheKey: stableNetworkImageCacheKey(url),
          fit: fit,
          // A catalogue refresh brings new presigned links for the same file.
          useOldImageOnUrlChange: true,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, _) => const SizedBox.shrink(),
          errorWidget: (_, _, _) => const SizedBox.shrink(),
        );
        final radius = borderRadius;
        return radius == null
            ? picture
            : ClipRRect(borderRadius: radius, child: picture);
      },
    );
  }
}
