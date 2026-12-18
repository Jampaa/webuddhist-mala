/// App-wide constants.
class AppConfig {
  AppConfig._();

  /// WeBuddhist production API (v1 root). v2 routes are reached with
  /// [v2Prefix], exactly as WeBuddhist-app's `ApiConfig` does.
  static const String apiBaseUrl = 'https://api.webuddhist.com/api/v1';

  /// Dio normalises dot segments, so `'$v2Prefix/accumulations'` is sent to
  /// `/api/v2/accumulations`.
  static const String v2Prefix = '/../v2';

  /// Font family for Tibetan mantra script (bundled, same as WeBuddhist-app).
  static const String tibetanContentFont = 'WBTibetanContent';

  /// Until the app has sign-in, every count is stored under this id. The
  /// local store keys entries `userId:presetId` like WeBuddhist-app's, so a
  /// later sign-in can migrate them to the real user id.
  static const String localUserId = 'local';
}
