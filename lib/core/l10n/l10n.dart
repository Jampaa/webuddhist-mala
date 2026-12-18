// ignore_for_file: non_constant_identifier_names

import 'package:flutter/widgets.dart';

/// English UI strings.
///
/// Keys and wording match WeBuddhist-app's `app_en.arb` (`mala_*`, `retry`,
/// `cancel`, ...) and are read the same way (`context.l10n.mala_sound`), so
/// widgets can move into WeBuddhist-app unchanged and pick up its generated,
/// translated `AppLocalizations`. Strings that exist only here (the Bluetooth
/// mala) are prefixed `mala_device_`; add them to the .arb files when merging.
class AppLocalizations {
  const AppLocalizations();

  // ---- Shared (WeBuddhist-app keys) ----
  String get something_went_wrong => 'Something went wrong. Please try again';
  String get cancel => 'Cancel';
  String get share => 'Share';
  String get ai_confirm => 'Confirm';
  String get retry => 'Retry';
  String get close => 'Close';
  String get share_mala_message =>
      "I've been using this digital mala on WeBuddhist and wanted to share it "
      "with you. It's an easy way to practice wherever you go.";

  // ---- Mala (WeBuddhist-app keys) ----
  String get mala_add_mala_round => 'Add mala round';
  String get mala_add_rounds_title => 'Add mala rounds:';
  String get mala_add_rounds_message =>
      'Add the mala rounds you did outside the app';
  String mala_rounds_unit(int count) => count == 1 ? 'round' : 'rounds';
  String get mala_sound => 'Sound';
  String get mala_vibration => 'Vibration';
  String get mala_reset_count => 'Reset count';
  String get mala_reset_title => 'Reset this mala?';
  String get mala_reset_count_confirm =>
      'Your current count will go back to zero, but your accumulations will '
      'stay in your lifetime total';
  String get mala_reset_confirm => 'Reset';
  String mala_rounds_count(int count) => switch (count) {
    0 => '0 rounds',
    1 => '1 round',
    _ => '$count rounds',
  };
  String get mala_hand_layout_tooltip => 'Switch hand layout';
  String get mala_settings_section => 'Mala settings';
  String get mala_speed_normal => 'Normal';
  String get mala_show_full_mantra => 'Show full mantra';
  String mala_counter_semantics(int bead, int total, String rounds) =>
      'Count $bead of $total, $rounds';
  String get mala_all_time_accumulation => 'My all-time accumulation';
  String get mala_no_mantras => 'No mantras available';
  String get mala_failed_load_catalogue_error => 'Unable to load catalogue';
  String get mala_section_practice => 'Practice';
  String get mala_section_appearance => 'Appearance';
  String get mala_section_save_share => 'Save & share';
  String get mala_mantra_animation => 'Mantra animation';
  String get mala_play_animation => 'Play animation';
  String get mala_speed => 'Speed';
  String get mala_animation_off => 'Off';
  String get mala_bead_style => 'Bead style';
  String get mala_bead_default => 'Default';
  String get mala_use_this_style => 'Use this style';
  String get mala_bead_style_updated => 'Bead style updated';
  String get mala_change_image => 'Change image';
  String get mala_use_image => 'Use';
  String get mala_restore_default_image => 'Restore default';
  String get mala_image_updated => 'Image updated';
  String get mala_images_empty => 'No images available';
  String get mala_images_load_error => 'Could not load images';
  String get mala_beads_load_error => 'Could not load bead styles';
  String get mala_appearance_save_failed => "Couldn't save. Please try again";

  // ---- This app only ----
  String get mala_app_title => 'WeBuddhist Mala';
  String get mala_section_language => 'Language';
  String get mala_content_language => 'Mantra language';
  String get mala_language_en => 'English';
  String get mala_language_bo => 'བོད་ཡིག  Tibetan';

  // ---- Bluetooth mala (this app only) ----
  String get mala_device_section => 'Bluetooth mala';
  String get mala_device_sheet_title => 'Bluetooth mala';
  String get mala_device_connect_prompt => 'Connect your mala';
  String get mala_device_connected => 'Connected';
  String get mala_device_connecting => 'Connecting…';
  String get mala_device_reconnecting => 'Waiting for your mala…';
  String get mala_device_disconnected => 'Not connected';
  String get mala_device_bluetooth_off => 'Bluetooth is off';
  String get mala_device_bluetooth_unauthorized =>
      'Allow Bluetooth for WeBuddhist Mala in Settings';
  String get mala_device_bluetooth_unsupported =>
      "Bluetooth isn't available on this device";
  String get mala_device_bluetooth_not_allowed => 'Bluetooth not allowed';
  String get mala_device_unavailable => 'Not available';
  String get mala_device_searching => 'Looking for malas nearby…';
  String get mala_device_none_found =>
      'Turn on your mala and keep it close to your phone.';
  String get mala_device_scan_again => 'Search again';
  String get mala_device_connect => 'Connect';
  String get mala_device_disconnect => 'Disconnect';
  String get mala_device_reconnect => 'Reconnect';
  String get mala_device_forget => 'Forget this mala';
  String get mala_device_forget_title => 'Forget this mala?';
  String get mala_device_forget_confirm => 'Forget';
  String get mala_device_forget_message =>
      'Your phone will stop connecting to it. Beads already counted stay in '
      'your mantras.';
  String get mala_device_identify => 'Find my mala';
  String get mala_device_identify_sent => 'Your mala should blink now';
  String get mala_device_haptics => 'Vibrate mala at each round';
  String get mala_device_battery => 'Battery';
  String get mala_device_firmware => 'Firmware';
  String mala_device_counting_into(String title) =>
      'Beads from your mala count into $title';
  String get mala_device_offline_title => 'Beads counted on your mala';
  String mala_device_offline_message(int count) =>
      'Your mala counted ${formatCount(count)} '
      '${count == 1 ? 'bead' : 'beads'} while it was not connected.';
  String mala_device_offline_add(String title) => 'Add to $title';
  String get mala_device_offline_discard => 'Discard';
  String mala_device_offline_added(int count) =>
      'Added ${formatCount(count)} ${count == 1 ? 'bead' : 'beads'} '
      'from your mala';
  String get mala_device_demo_hint => 'Demo mala for testing without hardware';
  String get mala_device_demo_press => 'Press bead (demo)';
  String get mala_device_demo_reset => 'Hold to reset (demo)';
  String get mala_device_connect_failed =>
      "Couldn't connect. Make sure your mala is on and nearby.";
}

/// `1234567` → `1,234,567`.
String formatCount(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => const AppLocalizations();

  /// Tibetan UI locale: numbers are shown in Tibetan digits. Always false in
  /// this English-only app; kept so widgets read it as in WeBuddhist-app.
  bool get isTibetanLocale =>
      Localizations.localeOf(this).languageCode.toLowerCase() == 'bo';
}
