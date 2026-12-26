import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/src/wire.dart';
import 'package:yandex_id_login/src/yandex_id_result.dart';

Matcher _isMalformed() => isA<YandexIdFailure>()
    .having((f) => f.code, 'code', YandexIdFailureCode.unknown)
    .having(
      (f) => f.message,
      'message',
      startsWith('Malformed platform reply'),
    );

void main() {
  group('success', () {
    test('decodes every field', () {
      expect(
        decodeResult({
          'status': 'success',
          'token': 'tok',
          'expiresIn': 3600,
          'jwt': 'jwt',
        }),
        const YandexIdSuccess(token: 'tok', expiresIn: 3600, jwt: 'jwt'),
      );
    });

    test('decodes a reply that only has a token', () {
      expect(
        decodeResult({'status': 'success', 'token': 'tok'}),
        const YandexIdSuccess(token: 'tok'),
      );
    });

    test('ignores expiresIn and jwt of the wrong type', () {
      expect(
        decodeResult({
          'status': 'success',
          'token': 'tok',
          'expiresIn': '3600',
          'jwt': 42,
        }),
        const YandexIdSuccess(token: 'tok'),
      );
      expect(
        decodeResult({'status': 'success', 'token': 'tok', 'expiresIn': 1.5}),
        const YandexIdSuccess(token: 'tok'),
      );
    });

    test('treats an empty jwt as absent', () {
      expect(
        decodeResult({'status': 'success', 'token': 'tok', 'jwt': ''}),
        const YandexIdSuccess(token: 'tok'),
      );
    });

    for (final token in <Object?>[null, '', '   ', 42]) {
      test('is malformed when the token is ${token.runtimeType} "$token"', () {
        expect(
          decodeResult({'status': 'success', 'token': token}),
          _isMalformed(),
        );
      });
    }

    test('never puts the token into the failure message', () {
      final result = decodeResult({'status': 'success', 'token': 42});

      expect((result as YandexIdFailure).message, isNot(contains('42')));
    });
  });

  group('cancelled', () {
    const reasons = {
      'user': YandexIdCancelReason.user,
      'returnedWithoutResult': YandexIdCancelReason.returnedWithoutResult,
      'byApp': YandexIdCancelReason.byApp,
    };

    test('the table covers every reason', () {
      expect(reasons.values.toSet(), YandexIdCancelReason.values.toSet());
    });

    reasons.forEach((wire, reason) {
      test('decodes the reason "$wire"', () {
        expect(
          decodeResult({'status': 'cancelled', 'reason': wire}),
          YandexIdCancelled(reason),
        );
      });
    });

    for (final reason in <Object?>[null, 'somethingNew', 7]) {
      test('falls back to "user" for the reason "$reason"', () {
        expect(
          decodeResult({'status': 'cancelled', 'reason': reason}),
          const YandexIdCancelled(YandexIdCancelReason.user),
        );
      });
    }
  });

  group('failure', () {
    const codes = {
      'busy': YandexIdFailureCode.busy,
      'not_configured': YandexIdFailureCode.notConfigured,
      'no_activity': YandexIdFailureCode.noActivity,
      'no_view_controller': YandexIdFailureCode.noViewController,
      'sdk_error': YandexIdFailureCode.sdkError,
    };

    test('the table covers every code the platform side can send', () {
      expect(
        codes.values.toSet(),
        YandexIdFailureCode.values.toSet()
          ..remove(YandexIdFailureCode.unsupportedPlatform)
          ..remove(YandexIdFailureCode.unknown),
      );
    });

    codes.forEach((wire, code) {
      test('decodes the code "$wire" with its message', () {
        expect(
          decodeResult({'status': 'failure', 'code': wire, 'message': 'why'}),
          YandexIdFailure(code, message: 'why'),
        );
      });
    });

    test('maps an unknown code to "unknown" and keeps the message', () {
      expect(
        decodeResult({'status': 'failure', 'code': 'new', 'message': 'why'}),
        const YandexIdFailure(YandexIdFailureCode.unknown, message: 'why'),
      );
    });

    test('drops a message of the wrong type', () {
      expect(
        decodeResult({'status': 'failure', 'code': 'busy', 'message': 1}),
        const YandexIdFailure(YandexIdFailureCode.busy),
      );
    });
  });

  group('malformed replies', () {
    for (final raw in <Object?>[null, 'success', 1, <Object?>[]]) {
      test('${raw.runtimeType} is not a map', () {
        expect(decodeResult(raw), _isMalformed());
      });
    }

    test('a map without a status', () {
      expect(decodeResult(<Object?, Object?>{}), _isMalformed());
    });

    test('a map with an unknown status', () {
      expect(decodeResult({'status': 'later'}), _isMalformed());
    });
  });

  test('accepts the loosely typed map a method channel delivers', () {
    final Map<Object?, Object?> raw = {
      'status': 'success',
      'token': 'tok',
      'expiresIn': 10,
    };

    expect(
      decodeResult(raw),
      const YandexIdSuccess(token: 'tok', expiresIn: 10),
    );
  });

  test('the channel name is part of the protocol', () {
    expect(channelName, 'yandex_id_login');
  });
}
