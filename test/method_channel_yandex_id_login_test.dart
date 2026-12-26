import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/yandex_id_login.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelYandexIdLogin();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void respond(Future<Object?>? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);

  tearDown(() {
    messenger.setMockMethodCallHandler(platform.methodChannel, null);
  });

  test('uses the channel name of the protocol', () {
    expect(platform.methodChannel.name, 'yandex_id_login');
  });

  group('signIn', () {
    for (final strategy in YandexIdStrategy.values) {
      test('sends the "${strategy.name}" strategy to the platform', () async {
        respond((_) async => {'status': 'cancelled', 'reason': 'user'});

        await platform.signIn(strategy);

        expect(calls, hasLength(1));
        expect(calls.single.method, 'signIn');
        expect(calls.single.arguments, {'strategy': strategy.wireName});
      });
    }

    test('decodes the reply of the platform', () async {
      respond(
        (_) async => {'status': 'success', 'token': 'tok', 'expiresIn': 5},
      );

      expect(
        await platform.signIn(YandexIdStrategy.appFirst),
        const YandexIdSuccess(token: 'tok', expiresIn: 5),
      );
    });

    test('reports a malformed reply as a failure', () async {
      respond((_) async => 'nonsense');

      expect(
        await platform.signIn(YandexIdStrategy.appFirst),
        isA<YandexIdFailure>().having(
          (f) => f.code,
          'code',
          YandexIdFailureCode.unknown,
        ),
      );
    });

    test('turns a PlatformException into a failure', () async {
      respond((_) => throw PlatformException(code: 'E', message: 'native'));

      expect(
        await platform.signIn(YandexIdStrategy.appFirst),
        const YandexIdFailure(YandexIdFailureCode.unknown, message: 'native'),
      );
    });

    test('reports a platform without the plugin as unsupported', () async {
      final result = await platform.signIn(YandexIdStrategy.appFirst);

      expect(
        result,
        isA<YandexIdFailure>().having(
          (f) => f.code,
          'code',
          YandexIdFailureCode.unsupportedPlatform,
        ),
      );
    });
  });

  group('cancel', () {
    test('calls the platform', () async {
      respond((_) async => null);

      await platform.cancel();

      expect(calls.single.method, 'cancel');
      expect(calls.single.arguments, isNull);
    });

    test('does nothing on a platform without the plugin', () async {
      await expectLater(platform.cancel(), completes);
    });
  });
}
