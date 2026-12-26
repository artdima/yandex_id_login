import Foundation

/// Why a sign-in was cancelled. Raw values are part of the channel protocol.
enum CancelReason: String {
  case user
  case returnedWithoutResult
  case byApp
}

/// Why a sign-in failed. Raw values are part of the channel protocol.
enum FailureCode: String {
  case busy
  case notConfigured = "not_configured"
  case noViewController = "no_view_controller"
  case sdkError = "sdk_error"
}

/// The reply of the `signIn` channel method.
///
/// Must stay in sync with `lib/src/wire.dart` and the Android `Wire`.
enum WireResult: Equatable {
  case success(token: String, jwt: String?)
  case cancelled(CancelReason)
  case failure(FailureCode, message: String?)

  static let channelName = "yandex_id_login"

  var dictionary: [String: Any] {
    switch self {
    case .success(let token, let jwt):
      var reply: [String: Any] = ["status": "success", "token": token]
      if let jwt, !jwt.isEmpty {
        reply["jwt"] = jwt
      }
      return reply
    case .cancelled(let reason):
      return ["status": "cancelled", "reason": reason.rawValue]
    case .failure(let code, let message):
      var reply: [String: Any] = ["status": "failure", "code": code.rawValue]
      if let message {
        reply["message"] = message
      }
      return reply
    }
  }
}
