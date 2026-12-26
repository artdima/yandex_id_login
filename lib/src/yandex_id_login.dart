import 'yandex_id_login_platform.dart';
import 'yandex_id_result.dart';
import 'yandex_id_strategy.dart';

/// Sign-in with Yandex ID.
///
/// ```dart
/// final result = await YandexIdLogin.signIn();
/// switch (result) {
///   case YandexIdSuccess(:final token):
///     await backend.signInWithYandex(token);
///   case YandexIdCancelled():
///     break; // The user changed their mind, there is nothing to report.
///   case YandexIdFailure(:final code, :final message):
///     log('Yandex sign-in failed: ${code.name} $message');
/// }
/// ```
abstract final class YandexIdLogin {
  /// Starts a sign-in and completes with its outcome.
  ///
  /// With [YandexIdStrategy.appFirst] the Yandex app is opened when one that
  /// supports sign-in is installed; otherwise, and always with
  /// [YandexIdStrategy.webOnly], the browser is used.
  ///
  /// The sign-in is always interactive: a result cached by the native SDK is
  /// never reused. Expected outcomes are returned, not thrown. Only one
  /// sign-in can run at a time; a second call completes with
  /// [YandexIdFailureCode.busy].
  static Future<YandexIdResult> signIn({
    YandexIdStrategy strategy = YandexIdStrategy.appFirst,
  }) => YandexIdLoginPlatform.instance.signIn(strategy);

  /// Cancels the sign-in in progress, if there is one.
  ///
  /// The pending [signIn] then completes with [YandexIdCancelReason.byApp].
  /// On Android this does nothing: there the sign-in screen always reports
  /// its own result.
  static Future<void> cancel() => YandexIdLoginPlatform.instance.cancel();
}
