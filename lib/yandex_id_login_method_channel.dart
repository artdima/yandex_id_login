import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'yandex_id_login_platform_interface.dart';

/// An implementation of [YandexIdLoginPlatform] that uses method channels.
class MethodChannelYandexIdLogin extends YandexIdLoginPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('yandex_id_login');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
