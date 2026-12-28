# yandex_id_login

Вход через Яндекс ID во Flutter-приложениях на iOS и Android.

[English version](README.md)

Плагин — обёртка над официальным Yandex LoginSDK. Он открывает установленное
приложение Яндекса для входа в одно касание, при его отсутствии использует
браузер и всегда завершает запрос, в том числе когда пользователь просто
вернулся в ваше приложение, не подтвердив вход.

Пакет неофициальный и не связан с Яндексом.

## Возможности

- Вход через установленное приложение Яндекса с автоматическим откатом в
  браузер.
- Режим «только браузер».
- `cancel()` и автоматическая отмена на iOS, когда пользователь вернулся из
  приложения Яндекса без результата. Лоадер не зависает.
- Результат значением: успех, отмена с причиной, ошибка с кодом. Ничего не
  нужно ловить через `catch`.
- Никакого кода Яндекса в `AppDelegate` и никакого `FlutterFragmentActivity`.

## Требования

| | |
|---|---|
| Flutter | 3.47 и новее |
| iOS | 15.0 и новее, включён Swift Package Manager (по умолчанию в актуальном Flutter) |
| Android | minSdk 24 |
| Нативные SDK | YandexLoginSDK 3.4 (iOS), authsdk 3.3.0 (Android) |

CocoaPods не поддерживается: YandexLoginSDK 3.3 и новее не публикуется в
каталоге CocoaPods.

## Установка

```sh
flutter pub add yandex_id_login
```

## Настройка

### 1. Регистрация приложения в Яндексе

Создайте приложение на [oauth.yandex.ru](https://oauth.yandex.ru) и добавьте
обе платформы:

- **iOS**: App ID — префикс команды и bundle identifier, например
  `A1B2C3D4E5.com.example.app`.
- **Android**: package name и отпечатки SHA-256 всех сертификатов, которыми
  подписываются сборки (debug, release и ключ магазина, если он переподписывает
  приложение).

По этим значениям Яндекс узнаёт ваше приложение при входе через приложение
Яндекса, поэтому они должны совпадать точно. Дальше понадобится **Client ID**
приложения.

### 2. Android

В `android/app/build.gradle.kts`:

```kotlin
android {
    defaultConfig {
        manifestPlaceholders["YANDEX_CLIENT_ID"] = "<ваш client id>"
    }
}
```

В `build.gradle` на Groovy та же строка выглядит так:
`manifestPlaceholders += [YANDEX_CLIENT_ID: "<ваш client id>"]`.

Это всё. `MainActivity` может оставаться обычным `FlutterActivity`.

### 3. iOS

В `ios/Runner/Info.plist` добавьте Client ID и URL-схему, по которой Яндекс
возвращается в приложение (`yx` и Client ID):

```xml
<key>YAClientId</key>
<string>ВАШ_CLIENT_ID</string>
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>YandexLoginSDK</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>yxВАШ_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

URL возврата плагин принимает сам, менять `AppDelegate` не нужно. Если ваш
`AppDelegate` обрабатывает входящие URL для других SDK, убедитесь, что он не
забирает URL со схемой `yx…`.

Больше ничего не требуется:

- Записи в `LSApplicationQueriesSchemes` не нужны. YandexLoginSDK 3.4
  открывает приложение Яндекса по универсальной ссылке и схемы не опрашивает.
- Associated Domains не нужны. SDK возвращается в приложение по URL-схеме
  выше. Если в приложении уже есть `applinks:yxВАШ_CLIENT_ID.oauth.yandex.ru`
  от прежней настройки, запись можно оставить: такой вид обратного вызова
  плагин тоже обрабатывает.

Flutter предлагает каждый входящий URL всем плагинам, поэтому плагин глубоких
ссылок, например `app_links`, тоже может получить URL возврата. Игнорируйте
ссылки со схемой `yx…` в своём обработчике на Dart. Сам плагин забирает URL
возврата, даже если его вход уже завершён, так что маршрутом в вашем
приложении он не станет.

## Использование

```dart
import 'package:yandex_id_login/yandex_id_login.dart';

final result = await YandexIdLogin.signIn();
switch (result) {
  case YandexIdSuccess(:final token):
    await backend.signInWithYandex(token);
  case YandexIdCancelled():
    break; // Пользователь передумал, сообщать не о чем.
  case YandexIdFailure(:final code, :final message):
    log('Вход через Яндекс не удался: ${code.name} $message');
}
```

`token` — OAuth-токен Яндекса. Отправьте его на бэкенд, а профиль пусть
бэкенд читает с `https://login.yandex.ru/info`. Бэкенду стоит также проверять,
что `client_id` в этом ответе — ваш собственный: иначе будет принят токен,
выданный любому другому приложению Яндекса.

### Стратегии

```dart
await YandexIdLogin.signIn(strategy: YandexIdStrategy.webOnly);
```

| Стратегия | Поведение |
|---|---|
| `appFirst` (по умолчанию) | Открывает приложение Яндекса, поддерживающее вход; если такого нет — браузер. |
| `webOnly` | Всегда браузер: `ASWebAuthenticationSession` на iOS, Chrome Custom Tab или WebView на Android. |

### Результаты

| Результат | Значение |
|---|---|
| `YandexIdSuccess` | `token`; `expiresIn` в секундах (только Android); `jwt` (только iOS). |
| `YandexIdCancelled` | `reason`: `user` (закрыл экран или отказал в доступе), `returnedWithoutResult` (вернулся из приложения Яндекса без подтверждения, iOS) или `byApp` (вы вызвали `cancel()`). |
| `YandexIdFailure` | `code`: `busy`, `notConfigured`, `noActivity`, `noViewController`, `sdkError`, `unsupportedPlatform` или `unknown`; в `message` — детали для логов. |

Каждый вход интерактивный: результат, закешированный нативным SDK, не
переиспользуется. Одновременно может идти только один вход.

### Отмена

```dart
await YandexIdLogin.cancel();
```

Ожидающий `signIn()` завершится с `YandexIdCancelReason.byApp`. На Android
`cancel()` ничего не делает: там экран входа всегда сам сообщает результат.

## Почему открывается браузер?

Нативные SDK открывают приложение Яндекса, только если установлено
приложение с поддержкой входа. Иначе они используют браузер, и никакая
настройка не заставит открыть приложение. Для версий SDK, которые использует
плагин, подходят:

- **iOS**: Яндекс, Яндекс Go, Яндекс Ключ. Другие приложения Яндекса,
  например Карты или Музыка, вход не обрабатывают.
- **Android**: SDK ищет Яндекс Браузер, Яндекс Старт, Яндекс с Алисой,
  Яндекс Go, Яндекс Почту, Яндекс Диск, Яндекс Банк и Яндекс Ключ.

На симуляторах и эмуляторах этих приложений нет, там всегда браузер.

## Тестирование вашего приложения

Подмените платформенную реализацию:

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

## Ограничения

- Только Android и iOS.
- Один Client ID на приложение, задаётся в нативной конфигурации.
- Права доступа настраиваются в приложении на oauth.yandex.ru, а не в коде.
- Плагин не запрашивает профиль пользователя и не отзывает токены.

## Лицензия

MIT. См. [LICENSE](LICENSE).
