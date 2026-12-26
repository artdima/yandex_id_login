# yandex_id_login example

A small app with two sign-in buttons, a Cancel button and the outcome of the
last attempt.

It builds and runs with a placeholder Client ID, which is enough to see the
sign-in screens open and the cancellation paths work. For a real sign-in,
register the example in your Yandex OAuth application (iOS App ID, Android
package name `ru.artdima.yandex_id_login_example` and the SHA-256 of your debug
certificate) and pass the Client ID:

- **iOS**: copy `ios/Flutter/YandexConfig.xcconfig.example` to
  `ios/Flutter/YandexConfig.xcconfig` and set `YANDEX_CLIENT_ID`.
- **Android**: pass the Gradle property `yandexClientId`, for example
  `ORG_GRADLE_PROJECT_yandexClientId=<client id> flutter run`.
