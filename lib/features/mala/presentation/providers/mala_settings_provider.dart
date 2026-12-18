import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/storage/storage_keys.dart';

/// The speeds offered for the mantra marquee, slowest first.
const List<double> kMalaMantraSpeedPresets = [0.5, 0.75, 1.0, 1.25, 1.5];
const double kMalaMantraSpeedDefault = 1.0;

/// Catalogue languages this app offers (this app only).
const List<String> kMalaContentLanguages = ['en', 'bo'];
const String kMalaContentLanguageDefault = 'en';

class MalaSettingsState {
  const MalaSettingsState({
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.leftHanded = false,
    this.playAnimation = true,
    this.mantraSpeed = kMalaMantraSpeedDefault,
    this.contentLanguage = kMalaContentLanguageDefault,
  });

  final bool soundEnabled;
  final bool vibrationEnabled;

  /// Counter sits on the right (thumb-side for a left hand) when true.
  final bool leftHanded;

  /// Whether the mantra lines scroll. When false they stand still.
  final bool playAnimation;

  /// Marquee speed multiplier, always one of [kMalaMantraSpeedPresets].
  final double mantraSpeed;

  /// Language the mantra catalogue is fetched in (`en` or `bo`).
  final String contentLanguage;

  MalaSettingsState copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? leftHanded,
    bool? playAnimation,
    double? mantraSpeed,
    String? contentLanguage,
  }) => MalaSettingsState(
    soundEnabled: soundEnabled ?? this.soundEnabled,
    vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    leftHanded: leftHanded ?? this.leftHanded,
    playAnimation: playAnimation ?? this.playAnimation,
    mantraSpeed: mantraSpeed ?? this.mantraSpeed,
    contentLanguage: contentLanguage ?? this.contentLanguage,
  );
}

/// The preset closest to [speed], so a value saved by an older build lands
/// on a chip.
double snapMalaMantraSpeed(double speed) {
  var best = kMalaMantraSpeedPresets.first;
  for (final preset in kMalaMantraSpeedPresets) {
    if ((preset - speed).abs() < (best - speed).abs()) best = preset;
  }
  return best;
}

/// Mala settings, saved in SharedPreferences under WeBuddhist-app's keys.
///
/// Unlike WeBuddhist-app, the preferences are already loaded when this is
/// created, so the first frame shows the saved hand layout and speed.
class MalaSettingsNotifier extends StateNotifier<MalaSettingsState> {
  MalaSettingsNotifier(this._prefs) : super(_read(_prefs));

  final SharedPreferences _prefs;

  static MalaSettingsState _read(SharedPreferences prefs) {
    final language = prefs.getString(StorageKeys.malaContentLanguage);
    return MalaSettingsState(
      soundEnabled: prefs.getBool(StorageKeys.malaSoundEnabled) ?? true,
      vibrationEnabled: prefs.getBool(StorageKeys.malaVibrationEnabled) ?? true,
      leftHanded: prefs.getBool(StorageKeys.malaLeftHanded) ?? false,
      playAnimation: prefs.getBool(StorageKeys.malaPlayAnimation) ?? true,
      mantraSpeed: snapMalaMantraSpeed(
        prefs.getDouble(StorageKeys.malaMantraSpeed) ?? kMalaMantraSpeedDefault,
      ),
      contentLanguage: kMalaContentLanguages.contains(language)
          ? language!
          : kMalaContentLanguageDefault,
    );
  }

  Future<void> setSoundEnabled(bool enabled) async {
    state = state.copyWith(soundEnabled: enabled);
    await _prefs.setBool(StorageKeys.malaSoundEnabled, enabled);
  }

  Future<void> setVibrationEnabled(bool enabled) async {
    state = state.copyWith(vibrationEnabled: enabled);
    await _prefs.setBool(StorageKeys.malaVibrationEnabled, enabled);
  }

  Future<void> setLeftHanded(bool leftHanded) async {
    state = state.copyWith(leftHanded: leftHanded);
    await _prefs.setBool(StorageKeys.malaLeftHanded, leftHanded);
  }

  Future<void> setPlayAnimation(bool play) async {
    state = state.copyWith(playAnimation: play);
    await _prefs.setBool(StorageKeys.malaPlayAnimation, play);
  }

  Future<void> setMantraSpeed(double speed) async {
    final snapped = snapMalaMantraSpeed(speed);
    state = state.copyWith(mantraSpeed: snapped);
    await _prefs.setDouble(StorageKeys.malaMantraSpeed, snapped);
  }

  Future<void> setContentLanguage(String language) async {
    if (!kMalaContentLanguages.contains(language)) return;
    state = state.copyWith(contentLanguage: language);
    await _prefs.setString(StorageKeys.malaContentLanguage, language);
  }
}

final malaSettingsProvider =
    StateNotifierProvider<MalaSettingsNotifier, MalaSettingsState>((ref) {
      return MalaSettingsNotifier(ref.watch(sharedPreferencesProvider));
    });
