import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'wire.dart';
import 'yandex_id_login_platform.dart';
import 'yandex_id_result.dart';
import 'yandex_id_strategy.dart';

/// The default [YandexIdLoginPlatform], backed by a method channel.
class MethodChannelYandexIdLogin extends YandexIdLoginPlatform {
  /// The channel shared with the native side.
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel(channelName);

  @override
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) async {
    try {
      final reply = await methodChannel.invokeMethod<Object?>(
        'signIn',
        <String, Object?>{'strategy': strategy.wireName},
      );
      return decodeResult(reply);
    } on MissingPluginException {
      return const YandexIdFailure(
        YandexIdFailureCode.unsupportedPlatform,
        message: 'yandex_id_login has no implementation on this platform.',
      );
    } on PlatformException catch (error) {
      return YandexIdFailure(
        YandexIdFailureCode.unknown,
        message: error.message,
      );
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await methodChannel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Nothing to cancel on a platform without an implementation.
    }
  }
}
