import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'wire.dart';
import 'yandex_id_login_platform.dart';

/// The default [YandexIdLoginPlatform], backed by a method channel.
class MethodChannelYandexIdLogin extends YandexIdLoginPlatform {
  /// The channel shared with the native side.
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel(channelName);
}
