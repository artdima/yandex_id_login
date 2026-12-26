import 'package:flutter_test/flutter_test.dart';
import 'package:yandex_id_login/src/yandex_id_result.dart';
import 'package:yandex_id_login/src/yandex_id_strategy.dart';

/// Compiles only while the switch covers every subtype of [YandexIdResult].
String _kind(YandexIdResult result) => switch (result) {
  YandexIdSuccess() => 'success',
  YandexIdCancelled() => 'cancelled',
  YandexIdFailure() => 'failure',
};

void main() {
  group('YandexIdSuccess', () {
    test('is equal when every field matches', () {
      const a = YandexIdSuccess(token: 't', expiresIn: 60, jwt: 'j');
      const b = YandexIdSuccess(token: 't', expiresIn: 60, jwt: 'j');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('differs when any field differs', () {
      const base = YandexIdSuccess(token: 't', expiresIn: 60, jwt: 'j');

      expect(
        base,
        isNot(const YandexIdSuccess(token: 'x', expiresIn: 60, jwt: 'j')),
      );
      expect(
        base,
        isNot(const YandexIdSuccess(token: 't', expiresIn: 61, jwt: 'j')),
      );
      expect(
        base,
        isNot(const YandexIdSuccess(token: 't', expiresIn: 60, jwt: 'x')),
      );
      expect(base, isNot(const YandexIdSuccess(token: 't')));
    });

    test('toString never reveals the token or the JWT', () {
      const result = YandexIdSuccess(
        token: 'secret-token',
        expiresIn: 3600,
        jwt: 'secret-jwt',
      );

      final text = result.toString();

      expect(text, isNot(contains('secret-token')));
      expect(text, isNot(contains('secret-jwt')));
      expect(text, contains('3600'));
    });

    test('toString shows that the JWT is absent', () {
      expect(
        const YandexIdSuccess(token: 'secret-token').toString(),
        'YandexIdSuccess(token: ***, expiresIn: null, jwt: null)',
      );
    });
  });

  group('YandexIdCancelled', () {
    test('is equal for the same reason only', () {
      const user = YandexIdCancelled(YandexIdCancelReason.user);

      expect(user, const YandexIdCancelled(YandexIdCancelReason.user));
      expect(
        user.hashCode,
        const YandexIdCancelled(YandexIdCancelReason.user).hashCode,
      );
      expect(user, isNot(const YandexIdCancelled(YandexIdCancelReason.byApp)));
    });

    test('toString names the reason', () {
      expect(
        const YandexIdCancelled(YandexIdCancelReason.returnedWithoutResult)
            .toString(),
        'YandexIdCancelled(returnedWithoutResult)',
      );
    });
  });

  group('YandexIdFailure', () {
    test('is equal when code and message match', () {
      const a = YandexIdFailure(YandexIdFailureCode.busy, message: 'm');
      const b = YandexIdFailure(YandexIdFailureCode.busy, message: 'm');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const YandexIdFailure(YandexIdFailureCode.busy)));
      expect(
        a,
        isNot(const YandexIdFailure(YandexIdFailureCode.unknown, message: 'm')),
      );
    });

    test('toString names the code and the message', () {
      expect(
        const YandexIdFailure(
          YandexIdFailureCode.sdkError,
          message: 'boom',
        ).toString(),
        'YandexIdFailure(sdkError, message: boom)',
      );
    });
  });

  test('results of different kinds are never equal', () {
    const results = <YandexIdResult>[
      YandexIdSuccess(token: 't'),
      YandexIdCancelled(YandexIdCancelReason.user),
      YandexIdFailure(YandexIdFailureCode.unknown),
    ];

    expect(results.toSet(), hasLength(3));
    expect(results.map(_kind), ['success', 'cancelled', 'failure']);
  });

  test('strategies map to the wire names of the platform protocol', () {
    expect(YandexIdStrategy.appFirst.wireName, 'appFirst');
    expect(YandexIdStrategy.webOnly.wireName, 'webOnly');
    expect(YandexIdStrategy.values, hasLength(2));
  });
}
