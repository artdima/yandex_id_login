// Keeps the READMEs honest: the snippets they show compile against the real
// API, and every result value the API can produce is documented.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/yandex_id_login.dart';

// The fake from the "Testing your app" section.
class FakeYandexIdLogin extends YandexIdLoginPlatform {
  @override
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) async =>
      const YandexIdSuccess(token: 'test-token');

  @override
  Future<void> cancel() async {}
}

// The switch from the "Usage" section, with the side effects replaced by
// values a test can check.
String handle(YandexIdResult result) {
  switch (result) {
    case YandexIdSuccess(:final token):
      return 'send $token to the backend';
    case YandexIdCancelled():
      break; // The user changed their mind, there is nothing to report.
    case YandexIdFailure(:final code, :final message):
      return 'Yandex sign-in failed: ${code.name} $message';
  }
  return 'nothing to report';
}

void main() {
  const readmes = ['README.md', 'README.ru.md'];
  final initial = YandexIdLoginPlatform.instance;

  tearDown(() => YandexIdLoginPlatform.instance = initial);

  test('the fake platform from the README replaces the real one', () async {
    YandexIdLoginPlatform.instance = FakeYandexIdLogin();

    expect(
      await YandexIdLogin.signIn(),
      const YandexIdSuccess(token: 'test-token'),
    );
    expect(
      await YandexIdLogin.signIn(strategy: YandexIdStrategy.webOnly),
      const YandexIdSuccess(token: 'test-token'),
    );
    await YandexIdLogin.cancel();
  });

  test('the usage switch from the README handles every result', () {
    expect(
      handle(const YandexIdSuccess(token: 'abc')),
      'send abc to the backend',
    );
    expect(
      handle(const YandexIdCancelled(YandexIdCancelReason.user)),
      'nothing to report',
    );
    expect(
      handle(const YandexIdFailure(YandexIdFailureCode.busy, message: 'm')),
      'Yandex sign-in failed: busy m',
    );
  });

  for (final path in readmes) {
    group(path, () {
      late String text;

      setUp(() => text = File(path).readAsStringSync());

      test('shows the public entry points', () {
        expect(text, contains('YandexIdLogin.signIn()'));
        expect(text, contains('YandexIdStrategy.webOnly'));
        expect(text, contains('YandexIdLogin.cancel()'));
        expect(text, contains('extends YandexIdLoginPlatform'));
      });

      test('documents every strategy, cancel reason and failure code', () {
        final names = [
          ...YandexIdStrategy.values.map((value) => value.name),
          ...YandexIdCancelReason.values.map((value) => value.name),
          ...YandexIdFailureCode.values.map((value) => value.name),
        ];
        for (final name in names) {
          expect(text, contains('`$name`'), reason: '$name is not documented');
        }
      });

      test('names the native configuration keys', () {
        expect(text, contains('YANDEX_CLIENT_ID'));
        expect(text, contains('YAClientId'));
        expect(text, contains('CFBundleURLSchemes'));
      });
    });
  }
}
