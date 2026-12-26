import 'yandex_id_result.dart';

/// Name of the method channel shared with the platform side.
const String channelName = 'yandex_id_login';

const Map<Object?, YandexIdCancelReason> _cancelReasons = {
  'user': YandexIdCancelReason.user,
  'returnedWithoutResult': YandexIdCancelReason.returnedWithoutResult,
  'byApp': YandexIdCancelReason.byApp,
};

const Map<Object?, YandexIdFailureCode> _failureCodes = {
  'busy': YandexIdFailureCode.busy,
  'not_configured': YandexIdFailureCode.notConfigured,
  'no_activity': YandexIdFailureCode.noActivity,
  'no_view_controller': YandexIdFailureCode.noViewController,
  'sdk_error': YandexIdFailureCode.sdkError,
};

/// Converts the reply of the platform `signIn` method into a result.
///
/// Never throws: a reply the plugin does not understand becomes a
/// [YandexIdFailure] with [YandexIdFailureCode.unknown].
YandexIdResult decodeResult(Object? raw) {
  if (raw is! Map) {
    return _malformed('the reply is not a map');
  }
  final status = raw['status'];
  switch (status) {
    case 'success':
      final token = raw['token'];
      if (token is! String || token.trim().isEmpty) {
        return _malformed('a successful reply has no token');
      }
      final expiresIn = raw['expiresIn'];
      final jwt = raw['jwt'];
      return YandexIdSuccess(
        token: token,
        expiresIn: expiresIn is int ? expiresIn : null,
        jwt: jwt is String && jwt.isNotEmpty ? jwt : null,
      );
    case 'cancelled':
      return YandexIdCancelled(
        _cancelReasons[raw['reason']] ?? YandexIdCancelReason.user,
      );
    case 'failure':
      final message = raw['message'];
      return YandexIdFailure(
        _failureCodes[raw['code']] ?? YandexIdFailureCode.unknown,
        message: message is String ? message : null,
      );
    default:
      return _malformed('unknown status "$status"');
  }
}

YandexIdFailure _malformed(String detail) => YandexIdFailure(
  YandexIdFailureCode.unknown,
  message: 'Malformed platform reply: $detail.',
);
