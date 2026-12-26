import 'package:flutter/foundation.dart';

/// Why a sign-in ended without a token and without an error.
enum YandexIdCancelReason {
  /// The user closed the Yandex screen or declined access.
  user,

  /// The user came back from the Yandex app without confirming. iOS only.
  returnedWithoutResult,

  /// The app called `YandexIdLogin.cancel()`.
  byApp,
}

/// What went wrong when a sign-in failed.
enum YandexIdFailureCode {
  /// Another sign-in is already in progress.
  busy,

  /// The Yandex client ID or its redirect URL scheme is missing from the
  /// native app configuration.
  notConfigured,

  /// Android: there is no foreground activity to start the sign-in from.
  noActivity,

  /// iOS: there is no view controller to present the sign-in from.
  noViewController,

  /// The Yandex SDK reported an error. See [YandexIdFailure.message].
  sdkError,

  /// The plugin has no implementation on the current platform.
  unsupportedPlatform,

  /// The platform side returned something the plugin did not understand.
  unknown,
}

/// The outcome of `YandexIdLogin.signIn()`.
///
/// Handle it with a `switch` over [YandexIdSuccess], [YandexIdCancelled] and
/// [YandexIdFailure]. Expected outcomes are never thrown.
@immutable
sealed class YandexIdResult {
  const YandexIdResult();
}

/// The user signed in.
final class YandexIdSuccess extends YandexIdResult {
  /// Creates a successful result.
  const YandexIdSuccess({required this.token, this.expiresIn, this.jwt});

  /// The Yandex OAuth access token.
  final String token;

  /// Token lifetime in seconds. Null on iOS, where the SDK does not report it.
  final int? expiresIn;

  /// The JSON Web Token with the user's data. iOS only, null on Android.
  final String? jwt;

  @override
  bool operator ==(Object other) =>
      other is YandexIdSuccess &&
      other.token == token &&
      other.expiresIn == expiresIn &&
      other.jwt == jwt;

  @override
  int get hashCode => Object.hash(token, expiresIn, jwt);

  /// Never includes the token or the JWT, so results are safe to log.
  @override
  String toString() =>
      'YandexIdSuccess(token: ***, expiresIn: $expiresIn, '
      'jwt: ${jwt == null ? 'null' : '***'})';
}

/// The sign-in was cancelled.
final class YandexIdCancelled extends YandexIdResult {
  /// Creates a cancelled result.
  const YandexIdCancelled(this.reason);

  /// Who or what cancelled the sign-in.
  final YandexIdCancelReason reason;

  @override
  bool operator ==(Object other) =>
      other is YandexIdCancelled && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'YandexIdCancelled(${reason.name})';
}

/// The sign-in failed.
final class YandexIdFailure extends YandexIdResult {
  /// Creates a failed result.
  const YandexIdFailure(this.code, {this.message});

  /// The kind of failure.
  final YandexIdFailureCode code;

  /// A human-readable detail for logs. Not meant to be shown to users.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is YandexIdFailure &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'YandexIdFailure(${code.name}, message: $message)';
}
