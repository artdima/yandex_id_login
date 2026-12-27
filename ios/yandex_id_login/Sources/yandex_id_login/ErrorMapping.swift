import AuthenticationServices
import Foundation

/// An error raised by YandexLoginSDK, together with the SDK's own message.
///
/// The SDK's error types are internal to it; only their `message` is public.
/// The SDK adapter fills in `sdkMessage` so the rest of the plugin does not
/// depend on SDK types.
struct SDKFailure: Error {
  let underlying: Error
  let sdkMessage: String?
}

/// Turns errors of a sign-in attempt into channel replies.
enum ErrorMapping {
  /// - Parameter pendingCancelReason: set when the plugin itself asked the
  ///   SDK to cancel, so the cancellation is attributed to the right cause.
  static func classify(_ error: Error, pendingCancelReason: CancelReason?) -> WireResult {
    if let configuration = error as? ConfigurationError {
      return .failure(.notConfigured, message: configuration.message)
    }

    let failure = error as? SDKFailure
    let underlying = failure?.underlying ?? error
    let sdkMessage = failure?.sdkMessage

    if isCancellation(underlying, sdkMessage: sdkMessage) {
      return .cancelled(pendingCancelReason ?? .user)
    }
    if let sdkMessage, sdkMessage.contains(SDKMessage.missingURLScheme) {
      return .failure(.notConfigured, message: sdkMessage)
    }
    return .failure(
      .sdkError,
      message: redacted(sdkMessage ?? (underlying as NSError).localizedDescription))
  }

  /// Makes a message safe to log. Some SDK errors quote the callback URL,
  /// whose query carries the authorization code, so everything after `?` or
  /// `#` in a URL is dropped.
  static func redacted(_ message: String) -> String {
    message.replacingOccurrences(
      of: #"([A-Za-z][A-Za-z0-9+.\-]*:/[^\s?#]*)[?#]\S*"#,
      with: "$1?<redacted>",
      options: .regularExpression)
  }

  static func isCancellation(_ error: Error, sdkMessage: String?) -> Bool {
    let nsError = error as NSError
    switch (nsError.domain, nsError.code) {
    case (NSURLErrorDomain, NSURLErrorCancelled),
      (ASWebAuthenticationSessionErrorDomain, ASWebAuthenticationSessionError.canceledLogin.rawValue),
      (SDKMessage.safariAuthenticationDomain, 1):
      return true
    default:
      break
    }
    guard let sdkMessage else { return false }
    return sdkMessage.contains(SDKMessage.closedWebView)
      || sdkMessage.contains(SDKMessage.accessDenied)
  }

  /// Fragments of YandexLoginSDK 3.4 messages the classification relies on.
  /// Re-check them whenever the SDK dependency is bumped.
  enum SDKMessage {
    static let closedWebView = "closed the view controller"
    static let accessDenied = "error: access_denied"
    static let missingURLScheme = "Couldn't find URL scheme"
    /// `SFAuthenticationErrorDomain`; the symbol is deprecated, the value is stable.
    static let safariAuthenticationDomain = "com.apple.SafariServices.Authentication"
  }
}
