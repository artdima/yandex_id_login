import UIKit
import YandexLoginSDK

/// What a successful Yandex sign-in yields.
struct LoginTokens: Equatable {
  let token: String
  let jwt: String
}

/// The part of YandexLoginSDK the plugin needs, behind a seam for tests.
///
/// Every error leaves this layer as an `SDKFailure`.
protocol LoginSDKClient: AnyObject {
  func activate(clientID: String) throws

  /// Drops the result cached by the SDK so the next sign-in is interactive.
  func logout() throws

  /// Starts a sign-in and returns the identifier used to cancel it.
  /// The completion is called at most once, on the main thread.
  func authorize(
    clientID: String,
    from viewController: UIViewController,
    webOnly: Bool,
    completion: @escaping (Result<LoginTokens, SDKFailure>) -> Void
  ) throws -> UUID

  func cancel(_ attempt: UUID)

  /// Returns true when the URL was a sign-in callback and has been consumed.
  func handleOpenURL(_ url: URL) -> Bool

  /// Returns true when the activity carried a sign-in callback.
  func handleUserActivity(_ userActivity: NSUserActivity) -> Bool
}

/// `LoginSDKClient` backed by the real SDK (3.3 or newer).
final class YandexLoginSDKClient: LoginSDKClient {
  private var sdk: YandexLoginSDK { .shared }

  func activate(clientID: String) throws {
    try wrapping { try sdk.activate(with: clientID) }
  }

  func logout() throws {
    try wrapping { try sdk.logout() }
  }

  func authorize(
    clientID: String,
    from viewController: UIViewController,
    webOnly: Bool,
    completion: @escaping (Result<LoginTokens, SDKFailure>) -> Void
  ) throws -> UUID {
    try wrapping {
      try sdk.authorize(
        with: clientID,
        parentViewController: viewController,
        authorizationStrategy: webOnly ? .webOnly : .default,
        onStateGenerated: { _ in },
        completion: { result in
          switch result {
          case .success(let login):
            completion(.success(LoginTokens(token: login.token, jwt: login.jwt)))
          case .failure(let error):
            completion(.failure(Self.failure(from: error)))
          }
        })
    }
  }

  func cancel(_ attempt: UUID) {
    sdk.cancelAuthorization(attempt)
  }

  func handleOpenURL(_ url: URL) -> Bool {
    sdk.isURLRelatedToSDK(url: url) && sdk.tryHandleOpenURL(url)
  }

  func handleUserActivity(_ userActivity: NSUserActivity) -> Bool {
    sdk.tryHandleUserActivity(userActivity)
  }

  private func wrapping<T>(_ body: () throws -> T) throws -> T {
    do {
      return try body()
    } catch {
      throw Self.failure(from: error)
    }
  }

  private static func failure(from error: Error) -> SDKFailure {
    SDKFailure(underlying: error, sdkMessage: (error as? YandexLoginSDKError)?.message)
  }
}
