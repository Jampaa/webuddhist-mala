import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webuddhist_mala/app.dart';
import 'package:webuddhist_mala/core/storage/storage_keys.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_local_datasource.dart';
import 'package:webuddhist_mala/features/mala/data/datasources/mala_remote_datasource.dart';
import 'package:webuddhist_mala/features/mala/data/device/demo_mala_transport.dart';
import 'package:webuddhist_mala/features/mala/data/models/accumulator_model.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mala_image_option.dart';
import 'package:webuddhist_mala/features/mala/domain/entities/mala_skin.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_appearance_provider.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_device_provider.dart';
import 'package:webuddhist_mala/features/mala/presentation/providers/mala_providers.dart';
import 'package:webuddhist_mala/features/mala/presentation/services/mala_sound_player.dart';

/// Opens the mala Hive boxes in memory (no disk IO, so widget tests never
/// wait on real file writes) and empties them.
Future<void> openTestBoxes() async {
  Hive.init(Directory.systemTemp.createTempSync('mala_test').path);
  for (final name in [
    MalaLocalDataSource.boxName,
    MalaLocalDataSource.mediaBoxName,
  ]) {
    if (Hive.isBoxOpen(name)) await Hive.box<String>(name).close();
    await Hive.openBox<String>(name, bytes: Uint8List(0));
  }
  MalaAppearanceNotifier.resetRefreshed();
}

/// Fresh SharedPreferences with [values].
Future<SharedPreferences> testPrefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// The catalogue bundled with the app, read from disk.
Map<String, dynamic> bundledCatalogueJson() =>
    jsonDecode(File('assets/data/fallback_catalogue.json').readAsStringSync())
        as Map<String, dynamic>;

List<PresetAccumulatorModel> bundledPresets(String language) =>
    PresetAccumulatorsResponseModel.fromJson(
      bundledCatalogueJson()[language] as Map<String, dynamic>,
    ).accumulators;

/// Stands in for the WeBuddhist server. Every call fails (offline) unless a
/// result is set.
class FakeMalaRemote implements MalaRemoteDataSource {
  Map<String, List<PresetAccumulatorModel>> presets = {};
  List<MalaImageOption>? images;
  List<MalaSkin>? skinList;
  Map<String, List<int>> imageBytes = {};
  int presetFetches = 0;
  int imageFetches = 0;

  @override
  Dio get dio => throw UnimplementedError();

  @override
  Future<List<PresetAccumulatorModel>> fetchPresets({
    required String language,
  }) async {
    presetFetches++;
    final result = presets[language];
    if (result == null) throw Exception('offline');
    return result;
  }

  @override
  Future<List<MalaImageOption>> deityImages(String mantraId) async {
    imageFetches++;
    final result = images;
    if (result == null) throw Exception('offline');
    return result;
  }

  @override
  Future<List<MalaSkin>> skins() async {
    final result = skinList;
    if (result == null) throw Exception('offline');
    return result;
  }

  @override
  Future<List<int>> fetchImageBytes(String url) async {
    final key = url.split('?').first;
    final bytes = imageBytes[key];
    if (bytes == null) throw Exception('offline');
    return bytes;
  }
}

/// Counts clicks instead of playing audio.
class SilentSoundPlayer extends MalaSoundPlayer {
  int plays = 0;

  @override
  Future<void> init() async {}

  @override
  void play() => plays++;
}

/// Overrides that keep a test off the network, the audio plugin and
/// Bluetooth (the demo mala stands in).
List<Override> testOverrides({
  required SharedPreferences prefs,
  required FakeMalaRemote remote,
  SilentSoundPlayer? sound,
  DemoMalaTransport? device,
}) => [
  sharedPreferencesProvider.overrideWithValue(prefs),
  malaRemoteDataSourceProvider.overrideWithValue(remote),
  malaSoundPlayerProvider.overrideWithValue(sound ?? SilentSoundPlayer()),
  malaDeviceTransportProvider.overrideWithValue(
    device ?? DemoMalaTransport(scanDelay: Duration.zero),
  ),
];

/// The whole app, with a plain theme (no Inter download).
Widget testApp(List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MalaApp(theme: ThemeData.light(), darkTheme: ThemeData.dark()),
);

/// Plain text of a `Text` or `Text.rich` found by [key].
String textOf(WidgetTester tester, Key key) {
  final text = tester.widget<Text>(find.byKey(key));
  return text.data ?? text.textSpan!.toPlainText();
}
