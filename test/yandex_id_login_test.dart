import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/yandex_id_login.dart';

class _FakePlatform extends YandexIdLoginPlatform {
  final strategies = <YandexIdStrategy>[];
  int cancelCalls = 0;
  YandexIdResult reply = const YandexIdCancelled(YandexIdCancelReason.user);

  @override
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) async {
    strategies.add(strategy);
    return reply;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }
}

void main() {
  final initial = YandexIdLoginPlatform.instance;
  late _FakePlatform fake;

  setUp(() {
    fake = _FakePlatform();
    YandexIdLoginPlatform.instance = fake;
  });

  tearDown(() => YandexIdLoginPlatform.instance = initial);

  test('signIn opens the Yandex app first by default', () async {
    await YandexIdLogin.signIn();

    expect(fake.strategies, [YandexIdStrategy.appFirst]);
  });

  test('signIn passes the requested strategy to the platform', () async {
    await YandexIdLogin.signIn(strategy: YandexIdStrategy.webOnly);

    expect(fake.strategies, [YandexIdStrategy.webOnly]);
  });

  test('signIn returns the result of the platform unchanged', () async {
    const success = YandexIdSuccess(token: 'tok', expiresIn: 1, jwt: 'jwt');
    fake.reply = success;

    expect(await YandexIdLogin.signIn(), same(success));
  });

  test('cancel is forwarded to the platform', () async {
    await YandexIdLogin.cancel();

    expect(fake.cancelCalls, 1);
    expect(fake.strategies, isEmpty);
  });
}
