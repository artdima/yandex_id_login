## 0.1.0-dev.1

Initial development release.

* Sign-in with Yandex ID on iOS (YandexLoginSDK 3.4) and Android
  (authsdk 3.3.0).
* `YandexIdLogin.signIn()` opens an installed Yandex app and falls back to the
  browser. `YandexIdStrategy.webOnly` always uses the browser.
* `YandexIdLogin.cancel()` ends a pending sign-in.
* iOS: a sign-in is cancelled automatically when the user returns from the
  Yandex app without a result.
* iOS: a return URL that arrives after its sign-in is over is consumed and
  does not reach the app's router.
* Outcomes are values: `YandexIdSuccess`, `YandexIdCancelled` with a reason and
  `YandexIdFailure` with a code.
