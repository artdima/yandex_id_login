import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'method_channel_yandex_id_login.dart';
import 'yandex_id_result.dart';
import 'yandex_id_strategy.dart';

/// The interface that platform implementations of `yandex_id_login` extend.
///
/// Tests can replace [instance] with a fake that extends this class.
abstract class YandexIdLoginPlatform extends PlatformInterface {
  /// Creates the platform interface.
  YandexIdLoginPlatform() : super(token: _token);

  static final Object _token = Object();

  static YandexIdLoginPlatform _instance = MethodChannelYandexIdLogin();

  /// The implementation in use. Defaults to [MethodChannelYandexIdLogin].
  static YandexIdLoginPlatform get instance => _instance;

  /// Replaces the implementation, for example with a fake in tests.
  static set instance(YandexIdLoginPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Starts a sign-in with the given [strategy] and completes with its outcome.
  Future<YandexIdResult> signIn(YandexIdStrategy strategy) {
    throw UnimplementedError('signIn() has not been implemented.');
  }

  /// Cancels the sign-in in progress, if there is one.
  Future<void> cancel() {
    throw UnimplementedError('cancel() has not been implemented.');
  }
}
