/// How the Yandex sign-in screen is opened.
enum YandexIdStrategy {
  /// Opens an installed Yandex app, or the browser when none is available.
  appFirst('appFirst'),

  /// Always uses the browser, even when a Yandex app is installed.
  webOnly('webOnly');

  const YandexIdStrategy(this.wireName);

  /// The value sent to the platform side.
  final String wireName;
}
