import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../shared/domain/value_objects/responsive_image.dart';
import '../../domain/entities/mala_image_option.dart';
import '../../domain/entities/mala_skin.dart';
import '../models/accumulator_model.dart';

/// The public WeBuddhist v2 calls the mala needs without signing in: the
/// preset catalogue, bead skins, a mantra's deity gallery, and artwork bytes.
/// Errors are Dio's, unwrapped.
class MalaRemoteDataSource {
  MalaRemoteDataSource({required this.dio});

  final Dio dio;

  static const int _pageSize = 100;

  /// `GET /api/v2/accumulations?owner_type=platform`, every page.
  /// [language] localizes the embedded mantra title/text/pronunciation.
  Future<List<PresetAccumulatorModel>> fetchPresets({
    required String language,
  }) async {
    final all = <PresetAccumulatorModel>[];
    var skip = 0;
    while (true) {
      final response = await dio.get<Map<String, dynamic>>(
        ApiConfig.accumulationsV2Path,
        queryParameters: {
          'owner_type': 'platform',
          'skip': skip,
          'limit': _pageSize,
          'language': language,
        },
      );
      final page = PresetAccumulatorsResponseModel.fromJson(
        response.data ?? const {},
      );
      all.addAll(page.accumulators);
      skip += _pageSize;
      if (page.accumulators.length < _pageSize || all.length >= page.total) {
        break;
      }
    }
    return all;
  }

  /// `GET /mantras/{id}/images`, `deity_images` in `display_order`.
  Future<List<MalaImageOption>> deityImages(String mantraId) async {
    final response = await dio.get<Map<String, dynamic>>(
      '${ApiConfig.mantrasV2Path}/$mantraId/images',
    );
    final items = response.data?['deity_images'];
    if (items is! List) return const [];
    final parsed = <({int order, MalaImageOption option})>[];
    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'];
      final image = ResponsiveImage.fromJson(item['image']);
      if (id is! String || image == null) continue;
      parsed.add((
        order: (item['display_order'] as num?)?.toInt() ?? parsed.length,
        option: MalaImageOption(
          id: id,
          image: image,
          isDefault: item['is_default'] == true,
        ),
      ));
    }
    // Stable sort, so equal orders keep the server's order.
    final indexed = parsed.indexed.toList()
      ..sort((a, b) {
        final byOrder = a.$2.order.compareTo(b.$2.order);
        return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
      });
    return [for (final entry in indexed) entry.$2.option];
  }

  /// `GET /mala-skins`.
  Future<List<MalaSkin>> skins() async {
    final response = await dio.get<Map<String, dynamic>>(
      ApiConfig.malaSkinsV2Path,
    );
    final items = response.data?['mala_skins'];
    if (items is! List) return const [];
    return [
      for (final item in items)
        if (item is Map<String, dynamic> &&
            item['id'] is String &&
            item['url'] is String &&
            (item['url'] as String).isNotEmpty)
          MalaSkin(
            id: item['id'] as String,
            name: item['name'] as String? ?? '',
            url: item['url'] as String,
            isDefault: item['default'] == true || item['is_default'] == true,
          ),
    ];
  }

  /// Raw bytes of an artwork URL (presigned S3 link).
  Future<List<int>> fetchImageBytes(String url) async {
    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? const [];
  }
}
