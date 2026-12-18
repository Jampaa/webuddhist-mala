import 'package:flutter/widgets.dart';

/// Asset paths and icons, named as in WeBuddhist-app's `AppAssets`.
class AppAssets {
  AppAssets._();

  static const String homeMalaIcon = 'assets/images/mala-icon.png';
  static const String malaSound = 'assets/audios/mala.wav';
  static const String fallbackCatalogue = 'assets/data/fallback_catalogue.json';

  // The same Phosphor glyphs as WeBuddhist-app's icons
  // (`PhosphorIconsRegular.*` / `PhosphorIconsBold.*`). phosphor_flutter
  // 2.1.0, the latest, declares its icons by extending `IconData`, which
  // Flutter has since made `final`, so its Dart code no longer compiles. Its
  // fonts still ship with the package, so the glyphs are addressed directly
  // and nothing imports phosphor_flutter's Dart code.
  static const IconData arrowLeft = IconData(
    0xe058,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData caretRight = IconData(
    0xe13a,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData caretLeft2 = IconData(
    0xe138,
    fontFamily: _bold,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData caretRight2 = IconData(
    0xe13a,
    fontFamily: _bold,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData x = IconData(
    0xe4f6,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData check = IconData(
    0xe182,
    fontFamily: _bold,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData plus = IconData(
    0xe3d4,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData speedometer = IconData(
    0xee74,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData speakerSimpleHigh = IconData(
    0xe450,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData vibrate = IconData(
    0xe4d8,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData arrowCounterClockwise = IconData(
    0xe038,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData pencilSimple = IconData(
    0xe3b4,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData readerShare = IconData(
    0xe408,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData warningCircle = IconData(
    0xe4e2,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData translate = IconData(
    0xe4a2,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );

  // Bluetooth mala
  static const IconData bluetooth = IconData(
    0xe0da,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData bluetoothConnected = IconData(
    0xe0dc,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData bluetoothSlash = IconData(
    0xe0de,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData batteryFull = IconData(
    0xe0c0,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData batteryHigh = IconData(
    0xe0c2,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData batteryMedium = IconData(
    0xe0c6,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData batteryLow = IconData(
    0xe0c4,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData lightbulb = IconData(
    0xe2dc,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData trash = IconData(
    0xe4a6,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData info = IconData(
    0xe2ce,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );
  static const IconData plugs = IconData(
    0xeb56,
    fontFamily: _regular,
    fontPackage: _package,
    matchTextDirection: true,
  );

  static const String _package = 'phosphor_flutter';
  static const String _regular = 'PhosphorRegular';
  static const String _bold = 'PhosphorBold';
}
