import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'yandex_id_login_method_channel.dart';

abstract class YandexIdLoginPlatform extends PlatformInterface {
  /// Constructs a YandexIdLoginPlatform.
  YandexIdLoginPlatform() : super(token: _token);

  static final Object _token = Object();

  static YandexIdLoginPlatform _instance = MethodChannelYandexIdLogin();

  /// The default instance of [YandexIdLoginPlatform] to use.
  ///
  /// Defaults to [MethodChannelYandexIdLogin].
  static YandexIdLoginPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [YandexIdLoginPlatform] when
  /// they register themselves.
  static set instance(YandexIdLoginPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
