# yandex_id_login

Sign in with Yandex ID in Flutter apps on iOS and Android.

[Русская версия](README.ru.md)

The plugin wraps the official Yandex LoginSDK. It opens an installed Yandex
app for a one-tap sign-in, falls back to the browser when there is none, and
always completes the request, including when the user simply switches back to
your app without confirming.

This is an unofficial package and is not affiliated with Yandex.

## Features

- Sign-in through an installed Yandex app, with an automatic browser fallback.
- A browser-only mode.
- `cancel()`, and automatic cancellation on iOS when the user returns from the
  Yandex app without a result. No stuck loaders.
- Outcomes as values: success, cancellation with a reason, failure with a
  code. Nothing to `catch`.
- No Yandex code in your `AppDelegate` and no `FlutterFragmentActivity`.

## Requirements

| | |
|---|---|
| Flutter | 3.47 or newer |
| iOS | 15.0 or newer, Swift Package Manager enabled (the default in current Flutter) |
| Android | minSdk 24 |
| Native SDKs | YandexLoginSDK 3.4 (iOS), authsdk 3.3.0 (Android) |

CocoaPods is not supported: YandexLoginSDK 3.3 and newer are not published to
the CocoaPods trunk.

## Installation

```sh
flutter pub add yandex_id_login
```

## Setup

### 1. Register the app with Yandex

Create an application at [oauth.yandex.ru](https://oauth.yandex.ru) and add
both platforms:

- **iOS**: the App ID, which is the team prefix and the bundle identifier,
  for example `A1B2C3D4E5.com.example.app`.
- **Android**: the package name and the SHA-256 fingerprints of every
  certificate your builds are signed with (debug, release, and the store's
  signing key if the store re-signs the app).

Yandex uses these values to recognise your app when sign-in goes through a
Yandex app, so they have to match exactly. You will need the application's
**Client ID** below.

### 2. Android

In `android/app/build.gradle.kts`:

```kotlin
android {
    defaultConfig {
        manifestPlaceholders["YANDEX_CLIENT_ID"] = "<your client id>"
    }
}
```

In a Groovy `build.gradle` the same line is
`manifestPlaceholders += [YANDEX_CLIENT_ID: "<your client id>"]`.

That is all. `MainActivity` can stay a plain `FlutterActivity`.

### 3. iOS

In `ios/Runner/Info.plist`, add the Client ID and the URL scheme Yandex uses
to return to your app (`yx` followed by the Client ID):

```xml
<key>YAClientId</key>
<string>YOUR_CLIENT_ID</string>
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>YandexLoginSDK</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>yxYOUR_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

The plugin receives the return URL by itself; `AppDelegate` needs no changes.
If your `AppDelegate` handles incoming URLs for other SDKs, make sure it does
not consume URLs with the `yx…` scheme.

Nothing else is needed:

- No `LSApplicationQueriesSchemes` entries. YandexLoginSDK 3.4 opens the
  Yandex app through a universal link and does not query URL schemes.
- No Associated Domains. The SDK returns to your app through the URL scheme
  above. If the app already has `applinks:yxYOUR_CLIENT_ID.oauth.yandex.ru`
  from an older setup, it can stay: the plugin handles that form of the
  callback too.

Flutter offers every incoming URL to all plugins, so a deep-link plugin such
as `app_links` may also see the return URL. Ignore links with the `yx…` scheme
in your Dart link handler. The plugin itself consumes the return URL even when
its sign-in is already over, so it never becomes a route in your app.

## Usage

```dart
import 'package:yandex_id_login/yandex_id_login.dart';

final result = await YandexIdLogin.signIn();
switch (result) {
  case YandexIdSuccess(:final token):
    await backend.signInWithYandex(token);
  case YandexIdCancelled():
    break; // The user changed their mind, there is nothing to report.
  case YandexIdFailure(:final code, :final message):
    log('Yandex sign-in failed: ${code.name} $message');
}
```

`token` is a Yandex OAuth access token. Send it to your backend and let the
backend read the profile from `https://login.yandex.ru/info`. The backend
should also check that the `client_id` in that response is your own:
otherwise a token issued to any other Yandex application would be accepted.

### Strategies

```dart
await YandexIdLogin.signIn(strategy: YandexIdStrategy.webOnly);
```

| Strategy | Behaviour |
|---|---|
| `appFirst` (default) | Opens a Yandex app that supports sign-in; uses the browser when none is installed. |
| `webOnly` | Always uses the browser: `ASWebAuthenticationSession` on iOS, a Chrome Custom Tab or WebView on Android. |

### Results

| Result | Meaning |
|---|---|
| `YandexIdSuccess` | `token`; `expiresIn` in seconds (Android only); `jwt` (iOS only). |
| `YandexIdCancelled` | `reason` is `user` (closed the screen or declined access), `returnedWithoutResult` (came back from the Yandex app without confirming, iOS) or `byApp` (you called `cancel()`). |
| `YandexIdFailure` | `code` is `busy`, `notConfigured`, `noActivity`, `noViewController`, `sdkError`, `unsupportedPlatform` or `unknown`; `message` has details for logs. |

Every sign-in is interactive: a result cached by the native SDK is never
reused. Only one sign-in can run at a time.

### Cancelling

```dart
await YandexIdLogin.cancel();
```

The pending `signIn()` completes with `YandexIdCancelReason.byApp`. On Android
`cancel()` does nothing, because the sign-in screen always reports its own
result there.

## Why does the browser open?

The native SDKs open a Yandex app only if one that supports sign-in is
installed. Otherwise they fall back to the browser, and no setting can force
the app. With the SDK versions this plugin uses, these apps qualify:

- **iOS**: Yandex, Yandex Go, Yandex Key. Other Yandex apps, Maps or Music
  for example, do not handle sign-in.
- **Android**: the SDK looks for Yandex Browser, Yandex Start, Yandex with
  Alice, Yandex Go, Yandex Mail, Yandex Disk, Yandex Bank and Yandex Key.

Simulators and emulators have none of these apps, so they always use the
browser.

## Testing your app

Replace the platform implementation with a fake:

```dart
class FakeYandexIdLogin extends YandexIdLoginPlatform {
  @override
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) async =>
      const YandexIdSuccess(token: 'test-token');

  @override
  Future<void> cancel() async {}
}

setUp(() => YandexIdLoginPlatform.instance = FakeYandexIdLogin());
```

## Limitations

- Android and iOS only.
- One Client ID per app, set in the native configuration.
- Scopes are configured in the Yandex OAuth application, not at runtime.
- The plugin does not fetch the user profile and does not revoke tokens.

## License

MIT. See [LICENSE](LICENSE).
