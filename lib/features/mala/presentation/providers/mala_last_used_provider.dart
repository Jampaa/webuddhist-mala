import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/storage/storage_keys.dart';
import '../utils/mala_carousel_order.dart';

/// The preset the user last counted on in this app, per user, as in
/// WeBuddhist-app. The carousel opens on it next time.
class MalaLastUsedStore {
  MalaLastUsedStore({
    required String? Function(String key) read,
    required Future<void> Function(String key, String value) write,
    DateTime Function()? now,
  }) : _read = read,
       _write = write,
       _now = now ?? DateTime.now;

  final String? Function(String key) _read;
  final Future<void> Function(String key, String value) _write;
  final DateTime Function() _now;

  /// The last write, so a tap on the same preset within [_minWriteGap] is not
  /// written again.
  MalaLastUsed? _lastWritten;
  String? _lastWrittenUserId;
  static const _minWriteGap = Duration(seconds: 30);

  static String _key(String userId) =>
      '${StorageKeys.malaLastUsedPresetPrefix}$userId';

  /// The stored entry for [userId], or null if none or unreadable.
  MalaLastUsed? read(String? userId) {
    if (userId == null || userId.isEmpty) return null;
    final raw = _read(_key(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final presetId = json['preset_id'] as String?;
      final at = DateTime.tryParse((json['at'] as String?) ?? '');
      if (presetId == null || presetId.isEmpty || at == null) return null;
      return MalaLastUsed(presetId: presetId, at: at);
    } catch (_) {
      return null;
    }
  }

  /// Records a count on [presetId] now.
  Future<void> record(String? userId, String presetId) async {
    if (userId == null || userId.isEmpty || presetId.isEmpty) return;
    final now = _now();
    final last = _lastWritten;
    if (last != null &&
        _lastWrittenUserId == userId &&
        last.presetId == presetId &&
        now.difference(last.at) < _minWriteGap) {
      return;
    }
    final entry = MalaLastUsed(presetId: presetId, at: now);
    _lastWritten = entry;
    _lastWrittenUserId = userId;
    await _write(
      _key(userId),
      jsonEncode({
        'preset_id': entry.presetId,
        'at': entry.at.toUtc().toIso8601String(),
      }),
    );
  }
}

final malaLastUsedStoreProvider = Provider<MalaLastUsedStore>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return MalaLastUsedStore(
    read: prefs.getString,
    write: (key, value) => prefs.setString(key, value),
  );
});

/// Notes a counted bead or added rounds on [presetId].
void recordMalaPresetUsed(WidgetRef ref, String presetId) {
  unawaited(
    ref.read(malaLastUsedStoreProvider).record(AppConfig.localUserId, presetId),
  );
}
