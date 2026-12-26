import UIKit

@testable import yandex_id_login

/// Scriptable `LoginSDKClient` that records what the plugin asked for.
final class FakeLoginSDKClient: LoginSDKClient {
  typealias Completion = (Result<LoginTokens, SDKFailure>) -> Void

  private(set) var calls: [String] = []
  private(set) var authorizations: [(clientID: String, webOnly: Bool, attempt: UUID)] = []
  private(set) var completions: [Completion] = []
  private(set) var cancelled: [UUID] = []
  private(set) var handledURLs: [URL] = []

  var activateError: Error?
  var logoutError: Error?
  var authorizeError: Error?
  /// Result delivered synchronously from inside `authorize`, like a cached login.
  var synchronousResult: Result<LoginTokens, SDKFailure>?
  /// Mimics the SDK, which completes a cancelled attempt with `URLError(.cancelled)`.
  var completesOnCancel = true
  var consumesURLs = true

  func activate(clientID: String) throws {
    calls.append("activate(\(clientID))")
    if let activateError { throw activateError }
  }

  func logout() throws {
    calls.append("logout")
    if let logoutError { throw logoutError }
  }

  func authorize(
    clientID: String,
    from viewController: UIViewController,
    webOnly: Bool,
    completion: @escaping Completion
  ) throws -> UUID {
    calls.append("authorize")
    if let authorizeError { throw authorizeError }
    let attempt = UUID()
    authorizations.append((clientID, webOnly, attempt))
    completions.append(completion)
    if let synchronousResult { completion(synchronousResult) }
    return attempt
  }

  func cancel(_ attempt: UUID) {
    cancelled.append(attempt)
    guard completesOnCancel, let index = authorizations.firstIndex(where: { $0.attempt == attempt })
    else { return }
    completions[index](.failure(SDKFailure(underlying: URLError(.cancelled), sdkMessage: nil)))
  }

  func handleOpenURL(_ url: URL) -> Bool {
    handledURLs.append(url)
    return consumesURLs
  }

  func handleUserActivity(_ userActivity: NSUserActivity) -> Bool {
    calls.append("handleUserActivity")
    return consumesURLs
  }

  /// Completes the most recent authorization, as the SDK would later on.
  func complete(_ result: Result<LoginTokens, SDKFailure>) {
    completions.last?(result)
  }
}
