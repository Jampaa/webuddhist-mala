import 'package:equatable/equatable.dart';

/// An image the API serves in three sizes (`{thumbnail, medium, original}`),
/// as WeBuddhist-app's `ResponsiveImage`.
///
/// The URLs are presigned S3 links that expire, so anything cached is keyed
/// by [stableNetworkImageCacheKey], never by the full URL.
class ResponsiveImage extends Equatable {
  const ResponsiveImage({this.thumbnail, this.medium, this.original});

  final String? thumbnail;
  final String? medium;
  final String? original;

  bool get isEmpty => _blank(thumbnail) && _blank(medium) && _blank(original);

  /// The size for a small tile (grids, avatars).
  String? get small => _first([thumbnail, medium, original]);

  /// The size for full-width artwork.
  String? get large => _first([medium, original, thumbnail]);

  static ResponsiveImage? fromJson(Object? json) {
    if (json is String && json.isNotEmpty) {
      return ResponsiveImage(original: json, medium: json, thumbnail: json);
    }
    if (json is! Map) return null;
    final image = ResponsiveImage(
      thumbnail: json['thumbnail'] as String?,
      medium: json['medium'] as String?,
      original: json['original'] as String?,
    );
    return image.isEmpty ? null : image;
  }

  Map<String, dynamic> toJson() => {
    'thumbnail': thumbnail,
    'medium': medium,
    'original': original,
  };

  static bool _blank(String? s) => s == null || s.isEmpty;

  static String? _first(List<String?> urls) {
    for (final url in urls) {
      if (!_blank(url)) return url;
    }
    return null;
  }

  @override
  List<Object?> get props => [thumbnail, medium, original];
}

/// [url] without its query string: presigned links change their signature on
/// every fetch, so the path is what identifies the file.
String stableNetworkImageCacheKey(String url) {
  final q = url.indexOf('?');
  return q < 0 ? url : url.substring(0, q);
}
