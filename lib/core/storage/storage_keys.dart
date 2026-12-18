import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences keys. The mala ones have the same names and values as
/// WeBuddhist-app's `StorageKeys`.
class StorageKeys {
  StorageKeys._();

  /// Bead-tap sound on the mala counter. Default: true.
  static const String malaSoundEnabled = 'mala_sound_enabled';

  /// Haptic feedback on the mala counter. Default: true.
  static const String malaVibrationEnabled = 'mala_vibration_enabled';

  /// Mirror the mala counter for left-handed use. Default: false.
  static const String malaLeftHanded = 'mala_left_handed';

  /// Mantra marquee speed multiplier. Default: 1.0.
  static const String malaMantraSpeed = 'mala_mantra_speed';

  /// Whether the mantra marquee scrolls. Default: true.
  static const String malaPlayAnimation = 'mala_play_animation';

  /// Prefix + user id: the preset last counted on in this app, as JSON
  /// `{preset_id, at}`. Orders the mala carousel.
  static const String malaLastUsedPresetPrefix = 'mala_last_used_preset_';

  /// This app only: language of the mantra catalogue (`en` or `bo`).
  /// WeBuddhist-app takes it from the app's content language instead.
  static const String malaContentLanguage = 'mala_content_language';

  // ---- Bluetooth mala (this app only) ----

  /// The paired mala's platform id (a UUID on iOS), to reconnect to it.
  static const String malaDeviceId = 'mala_device_id';

  /// The paired mala's name, e.g. `WeBuddhist Mala 1A2B`.
  static const String malaDeviceName = 'mala_device_name';

  /// The mala's own bead number (it never goes back) last counted into a
  /// mantra. A higher number at the next connection means beads were
  /// counted on the mala while it was not connected.
  static const String malaDeviceBeads = 'mala_device_beads';

  /// True after Disconnect, until Reconnect: the app leaves the mala alone.
  static const String malaDevicePaused = 'mala_device_paused';

  /// Beads the mala counted while not connected, waiting for Add or Discard.
  static const String malaDeviceOfflineBeads = 'mala_device_offline_beads';
}

/// The app's [SharedPreferences], loaded in `main()` before the first frame
/// so settings are read synchronously and the layout never jumps.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider'),
);
