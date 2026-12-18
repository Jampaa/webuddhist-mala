import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../domain/entities/mantra_appearance.dart';
import '../models/accumulator_model.dart';

/// Per-`(userId, presetId)` local counting state.
///
/// [total], [syncedTotal], [totalCounted] and [accumulatorId] have the same
/// names and meaning as WeBuddhist-app's `LocalMalaState`, so a later sign-in
/// can sync these counts with its `MalaSyncManager` (everything counted here
/// is still `total > syncedTotal`, i.e. waiting to sync). [lifetimeTotal] is
/// this app's own all-time count, kept through resets.
class LocalMalaState {
  const LocalMalaState({
    this.total = 0,
    this.syncedTotal = 0,
    this.totalCounted = 0,
    this.accumulatorId,
    this.lifetimeTotal = 0,
  });

  /// The count on screen: `n/108` and the rounds come from it. Back to 0 on
  /// reset.
  final int total;

  /// Server-confirmed part of [total]. Always 0 until sign-in exists.
  final int syncedTotal;

  /// Server lifetime baseline. Always 0 until sign-in exists.
  final int totalCounted;
  final String? accumulatorId;

  /// Every bead ever counted here for this preset, resets included.
  final int lifetimeTotal;

  bool get isDirty => total > syncedTotal;

  LocalMalaState copyWith({
    int? total,
    int? syncedTotal,
    int? totalCounted,
    String? accumulatorId,
    int? lifetimeTotal,
  }) => LocalMalaState(
    total: total ?? this.total,
    syncedTotal: syncedTotal ?? this.syncedTotal,
    totalCounted: totalCounted ?? this.totalCounted,
    accumulatorId: accumulatorId ?? this.accumulatorId,
    lifetimeTotal: lifetimeTotal ?? this.lifetimeTotal,
  );

  Map<String, dynamic> toJson() => {
    'total': total,
    'syncedTotal': syncedTotal,
    'totalCounted': totalCounted,
    if (accumulatorId != null) 'accumulatorId': accumulatorId,
    'lifetimeTotal': lifetimeTotal,
  };

  factory LocalMalaState.fromJson(Map<String, dynamic> j) {
    final total = (j['total'] as num?)?.toInt() ?? 0;
    return LocalMalaState(
      total: total,
      syncedTotal: (j['syncedTotal'] as num?)?.toInt() ?? 0,
      totalCounted: (j['totalCounted'] as num?)?.toInt() ?? 0,
      accumulatorId: j['accumulatorId'] as String?,
      lifetimeTotal: (j['lifetimeTotal'] as num?)?.toInt() ?? total,
    );
  }
}

/// Hive-backed store for mala counts, the cached catalogue, the user's
/// per-mantra appearance and downloaded bead artwork.
///
/// Count keys are `userId:presetId` and catalogue keys
/// `catalogue:v3:{userId}:{language}`, as in WeBuddhist-app.
class MalaLocalDataSource {
  MalaLocalDataSource({this.userId = 'local'});

  /// Every key is namespaced by this id (see `AppConfig.localUserId`).
  final String userId;

  static const String boxName = 'mala_counts';

  /// Bead artwork bytes, keyed by the image URL without its presigned query.
  static const String mediaBoxName = 'mala_media';

  Box<String> get _box => Hive.box<String>(boxName);
  Box<String> get _media => Hive.box<String>(mediaBoxName);

  /// Open the boxes. Call once at startup, after `Hive.initFlutter()`.
  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox<String>(boxName);
    if (!Hive.isBoxOpen(mediaBoxName)) {
      await Hive.openBox<String>(mediaBoxName);
    }
  }

  /// Writes pending changes to disk (e.g. when the app goes to background).
  static Future<void> flush() async {
    if (Hive.isBoxOpen(boxName)) await Hive.box<String>(boxName).flush();
  }

  // ========== Counts ==========

  String _key(String presetId) => '$userId:$presetId';

  LocalMalaState read(String presetId) {
    final raw = _box.get(_key(presetId));
    if (raw == null) return const LocalMalaState();
    try {
      return LocalMalaState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('MalaLocalDataSource: unreadable count for $presetId: $e');
      return const LocalMalaState();
    }
  }

  /// Hive updates its in-memory copy at once, so [read] sees the write
  /// before the returned future (the disk write) completes.
  Future<void> write(String presetId, LocalMalaState s) =>
      _box.put(_key(presetId), jsonEncode(s.toJson()));

  /// Adds [delta] beads (one tap, or rounds counted outside the app) to the
  /// count and the all-time total.
  Future<LocalMalaState> addToTotal(String presetId, int delta) async {
    final s = read(presetId);
    if (delta <= 0) return s;
    final next = s.copyWith(
      total: s.total + delta,
      lifetimeTotal: s.lifetimeTotal + delta,
    );
    await write(presetId, next);
    return next;
  }

  /// Reset: the count goes back to zero; the all-time total stays.
  Future<void> clearSession(String presetId) async {
    final s = read(presetId);
    await write(
      presetId,
      LocalMalaState(
        totalCounted: s.totalCounted,
        lifetimeTotal: s.lifetimeTotal,
      ),
    );
  }

  // ========== Catalogue ==========

  String _catalogueKey(String language) => 'catalogue:v3:$userId:$language';

  List<PresetAccumulatorModel>? readCatalogue(String language) {
    final raw = _box.get(_catalogueKey(language));
    if (raw == null) return null;
    try {
      return [
        for (final item in jsonDecode(raw) as List<dynamic>)
          PresetAccumulatorModel.fromJson(item as Map<String, dynamic>),
      ];
    } catch (e) {
      debugPrint('MalaLocalDataSource: unreadable catalogue: $e');
      return null;
    }
  }

  /// Fires when the stored catalogue for [language] changes.
  Stream<void> watchCatalogue(String language) =>
      _box.watch(key: _catalogueKey(language)).map((_) {});

  Future<void> writeCatalogue(
    String language,
    List<PresetAccumulatorModel> presets,
  ) => _box.put(
    _catalogueKey(language),
    jsonEncode([for (final preset in presets) preset.toJson()]),
  );

  // ========== Appearance (this app only; WeBuddhist-app keeps it on the server) ==========

  String _appearanceKey(String mantraId) => 'appearance:$userId:$mantraId';

  MantraAppearance readAppearance(String mantraId) {
    final raw = _box.get(_appearanceKey(mantraId));
    if (raw == null) return MantraAppearance.none;
    try {
      return MantraAppearance.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return MantraAppearance.none;
    }
  }

  Future<void> writeAppearance(String mantraId, MantraAppearance appearance) =>
      appearance == MantraAppearance.none
      ? _box.delete(_appearanceKey(mantraId))
      : _box.put(_appearanceKey(mantraId), jsonEncode(appearance.toJson()));

  // ========== Bead artwork ==========

  Uint8List? readBeadImage(String cacheKey) {
    final raw = _media.get(cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeBeadImage(String cacheKey, List<int> bytes) =>
      _media.put(cacheKey, base64Encode(bytes));
}
