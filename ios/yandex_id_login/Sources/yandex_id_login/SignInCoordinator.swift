import UIKit

/// Runs one sign-in at a time and guarantees a single reply per request.
///
/// All methods must be called on the main thread, which is where Flutter
/// delivers method calls and where the SDK calls back.
final class SignInCoordinator {
  typealias Reply = ([String: Any]) -> Void

  private struct Pending {
    let id: Int
    let reply: Reply
    var attempt: UUID?
    var cancelReason: CancelReason?
  }

  private let sdk: LoginSDKClient
  private let clientID: () throws -> String
  private let viewController: () -> UIViewController?

  private var pending: Pending?
  private var lastID = 0

  init(
    sdk: LoginSDKClient,
    clientID: @escaping () throws -> String,
    viewController: @escaping () -> UIViewController?
  ) {
    self.sdk = sdk
    self.clientID = clientID
    self.viewController = viewController
  }

  var isSigningIn: Bool { pending != nil }

  func signIn(webOnly: Bool, reply: @escaping Reply) {
    guard pending == nil else {
      reply(WireResult.failure(.busy, message: "Another sign-in is in progress.").dictionary)
      return
    }

    let clientID: String
    do {
      clientID = try self.clientID()
    } catch {
      reply(ErrorMapping.classify(error, pendingCancelReason: nil).dictionary)
      return
    }
    guard let presenter = viewController() else {
      reply(
        WireResult.failure(
          .noViewController, message: "There is no view controller to present from."
        ).dictionary)
      return
    }
    do {
      try sdk.activate(clientID: clientID)
      // Without this the SDK would silently return its cached result.
      try sdk.logout()
    } catch {
      reply(ErrorMapping.classify(error, pendingCancelReason: nil).dictionary)
      return
    }

    lastID += 1
    let id = lastID
    pending = Pending(id: id, reply: reply, attempt: nil, cancelReason: nil)
    do {
      let attempt = try sdk.authorize(clientID: clientID, from: presenter, webOnly: webOnly) {
        [weak self] result in
        self?.finish(id: id, with: result)
      }
      // The completion may already have run synchronously.
      if pending?.id == id {
        pending?.attempt = attempt
      }
    } catch {
      complete(id: id, with: ErrorMapping.classify(error, pendingCancelReason: nil))
    }
  }

  /// Cancels the sign-in in progress on behalf of the app.
  func cancel() {
    cancel(reason: .byApp)
  }

  func cancel(reason: CancelReason) {
    guard let current = pending else { return }
    pending?.cancelReason = reason
    if let attempt = current.attempt {
      sdk.cancel(attempt)
    }
    // The SDK normally completes the attempt synchronously with a
    // cancellation error. Reply here if it did not.
    complete(id: current.id, with: .cancelled(reason))
  }

  /// Returns true when the URL was a sign-in callback and has been consumed.
  func handleOpenURL(_ url: URL) -> Bool {
    guard pending != nil else { return false }
    return sdk.handleOpenURL(url)
  }

  /// Returns true when the activity carried a sign-in callback.
  func handleUserActivity(_ userActivity: NSUserActivity) -> Bool {
    guard pending != nil else { return false }
    return sdk.handleUserActivity(userActivity)
  }

  private func finish(id: Int, with result: Result<LoginTokens, SDKFailure>) {
    guard let current = pending, current.id == id else { return }
    switch result {
    case .success(let tokens):
      complete(id: id, with: .success(token: tokens.token, jwt: tokens.jwt))
    case .failure(let failure):
      complete(
        id: id,
        with: ErrorMapping.classify(failure, pendingCancelReason: current.cancelReason))
    }
  }

  private func complete(id: Int, with result: WireResult) {
    guard let current = pending, current.id == id else { return }
    pending = nil
    current.reply(result.dictionary)
  }
}
