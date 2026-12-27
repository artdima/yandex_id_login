import UIKit
import os

/// Runs one sign-in at a time and guarantees a single reply per request.
///
/// All methods must be called on the main thread, which is where Flutter
/// delivers method calls and where the SDK calls back.
final class SignInCoordinator {
  typealias Reply = ([String: Any]) -> Void

  private struct Pending {
    let id: Int
    let reply: Reply
    let presenter: UIViewController
    var attempt: UUID?
    var cancelReason: CancelReason?
    var watchdog: ReturnWatchdog?
  }

  private let sdk: LoginSDKClient
  private let clientID: () throws -> String
  private let viewController: () -> UIViewController?
  private let scheduler: Scheduler
  private let now: () -> TimeInterval
  private let isPresentingModal: (UIViewController) -> Bool

  private var pending: Pending?
  private var lastID = 0

  private static let log = Logger(subsystem: "yandex_id_login", category: "sign-in")

  init(
    sdk: LoginSDKClient,
    clientID: @escaping () throws -> String,
    viewController: @escaping () -> UIViewController?,
    scheduler: Scheduler = MainQueueScheduler(),
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    isPresentingModal: @escaping (UIViewController) -> Bool = { $0.presentedViewController != nil }
  ) {
    self.sdk = sdk
    self.clientID = clientID
    self.viewController = viewController
    self.scheduler = scheduler
    self.now = now
    self.isPresentingModal = isPresentingModal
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
    pending = Pending(
      id: id, reply: reply, presenter: presenter, attempt: nil, cancelReason: nil, watchdog: nil)
    do {
      let attempt = try sdk.authorize(clientID: clientID, from: presenter, webOnly: webOnly) {
        [weak self] result in
        self?.finish(id: id, with: result)
      }
      // The completion may already have run synchronously.
      if pending?.id == id {
        pending?.attempt = attempt
        if !webOnly {
          startWatchdog(for: id)
        }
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
  ///
  /// A callback can outlive its sign-in: the attempt was cancelled meanwhile,
  /// or the callback relaunched the app. It is consumed all the same. Its URL
  /// belongs to the SDK alone, and passing it on would make Flutter treat it
  /// as a deep link into the app.
  func handleOpenURL(_ url: URL) -> Bool {
    if let current = pending, sdk.handleOpenURL(url) {
      current.watchdog?.callbackReceived()
      return true
    }
    return isStrayCallback(url)
  }

  /// Returns true when the activity carried a sign-in callback. A callback
  /// without its sign-in is consumed too, see `handleOpenURL`.
  func handleUserActivity(_ userActivity: NSUserActivity) -> Bool {
    if let current = pending, sdk.handleUserActivity(userActivity) {
      current.watchdog?.callbackReceived()
      return true
    }
    guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
      let url = userActivity.webpageURL
    else { return false }
    return isStrayCallback(url)
  }

  private func isStrayCallback(_ url: URL) -> Bool {
    guard let clientID = try? clientID() else { return false }
    return CallbackURL.matches(url, clientID: clientID)
  }

  // MARK: App lifecycle, feeds the return watchdog

  func applicationDidEnterBackground() {
    pending?.watchdog?.didEnterBackground(now: now())
  }

  func applicationDidBecomeActive() {
    guard let current = pending else { return }
    let presenting = isPresentingModal(current.presenter)
    #if DEBUG
      Self.log.debug(
        "became active during sign-in: presentingModal=\(presenting), watchdog=\(current.watchdog != nil)"
      )
    #endif
    current.watchdog?.didBecomeActive(isPresentingModal: presenting)
  }

  private func startWatchdog(for id: Int) {
    let watchdog = ReturnWatchdog(scheduler: scheduler) { [weak self] in
      guard let self, self.pending?.id == id else { return }
      self.cancel(reason: .returnedWithoutResult)
    }
    watchdog.start(now: now())
    pending?.watchdog = watchdog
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
    current.watchdog?.stop()
    current.reply(result.dictionary)
  }
}
