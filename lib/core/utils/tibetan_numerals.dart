/// Maps ASCII digits to Tibetan Unicode digits (U+0F20–U+0F29), as in
/// WeBuddhist-app.
const Map<String, String> englishToTibetanDigit = {
  '0': '༠',
  '1': '༡',
  '2': '༢',
  '3': '༣',
  '4': '༤',
  '5': '༥',
  '6': '༦',
  '7': '༧',
  '8': '༨',
  '9': '༩',
};

/// Converts each ASCII digit in [value] to its Tibetan counterpart.
String toTibetanDigits(Object value) => value
    .toString()
    .split('')
    .map((char) => englishToTibetanDigit[char] ?? char)
    .join();
