import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/yandex_id_login.dart';

class _FakePlatform extends YandexIdLoginPlatform {}

class _ImplementsPlatform implements YandexIdLoginPlatform {}

void main() {
  final initial = YandexIdLoginPlatform.instance;

  tearDown(() => YandexIdLoginPlatform.instance = initial);

  test('the default implementation uses the method channel', () {
    expect(initial, isA<MethodChannelYandexIdLogin>());
  });

  test('a subclass can replace the implementation', () {
    final fake = _FakePlatform();

    YandexIdLoginPlatform.instance = fake;

    expect(YandexIdLoginPlatform.instance, same(fake));
  });

  test('an implementation that does not extend the interface is rejected', () {
    expect(
      () => YandexIdLoginPlatform.instance = _ImplementsPlatform(),
      throwsAssertionError,
    );
  });
}
