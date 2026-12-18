import 'package:equatable/equatable.dart';

/// A bead skin from `GET /api/v2/mala-skins`, offered in the Bead style sheet.
class MalaSkin extends Equatable {
  const MalaSkin({
    required this.id,
    required this.name,
    required this.url,
    this.isDefault = false,
  });

  final String id;

  /// As sent by the server, e.g. `bodhi_seed` or `Dark Blue`.
  final String name;
  final String url;

  /// The server's default skin.
  final bool isDefault;

  /// `bodhi_seed` → `Bodhi seed`.
  String get displayName {
    final spaced = name.replaceAll('_', ' ').trim();
    if (spaced.isEmpty) return spaced;
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  factory MalaSkin.fromJson(Map<String, dynamic> json) => MalaSkin(
    id: json['id'] as String,
    name: (json['name'] as String?) ?? '',
    url: (json['url'] as String?) ?? '',
    isDefault: (json['default'] as bool?) ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    'default': isDefault,
  };

  @override
  List<Object?> get props => [id, name, url, isDefault];
}
