import 'package:flutter/painting.dart';

import '../constants/app_config.dart';

/// Whether [text] contains Tibetan script (U+0F00–U+0FFF).
bool containsTibetan(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x0F00 && rune <= 0x0FFF) return true;
  }
  return false;
}

/// [style] in the bundled Tibetan font when [text] is Tibetan, so titles
/// and transliterations from the `bo` catalogue render like WeBuddhist-app's
/// Tibetan UI; other text keeps [style] unchanged.
TextStyle? withScriptFont(TextStyle? style, String text) {
  if (!containsTibetan(text)) return style;
  return (style ?? const TextStyle()).copyWith(
    fontFamily: AppConfig.tibetanContentFont,
  );
}
