import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_config.dart';

/// API paths, named as in WeBuddhist-app's `ApiConfig`.
class ApiConfig {
  ApiConfig._();

  /// `GET` preset catalogue (`?owner_type=platform`). Public: without a token
  /// the server returns every preset, unfiltered by tradition.
  static const String accumulationsV2Path =
      '${AppConfig.v2Prefix}/accumulations';

  /// `GET` bead skins for the Bead style sheet.
  static const String malaSkinsV2Path = '${AppConfig.v2Prefix}/mala-skins';

  /// `GET {mantrasV2Path}/{mantra_id}/images` deity gallery.
  static const String mantrasV2Path = '${AppConfig.v2Prefix}/mantras';
}

/// Dio for the WeBuddhist API. Absolute URLs (S3 artwork) pass through
/// unchanged, so the same client downloads bead images.
Dio createApiDio() => Dio(
  BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
    headers: const {'Accept': 'application/json'},
  ),
);

final dioProvider = Provider<Dio>((ref) {
  final dio = createApiDio();
  ref.onDispose(dio.close);
  return dio;
});
