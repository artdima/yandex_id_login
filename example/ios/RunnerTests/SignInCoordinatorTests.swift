import AuthenticationServices
import XCTest

@testable import yandex_id_login

final class SignInCoordinatorTests: XCTestCase {

  private var sdk: FakeLoginSDKClient!
  private var presenter: UIViewController?
  private var clientIDResult: Result<String, Error>!
  private var replies: [NSDictionary]!
  private var coordinator: SignInCoordinator!
  private var scheduler: ManualScheduler!
  private var uptime: TimeInterval = 0
  private var presentingModal = false

  override func setUp() {
    super.setUp()
    sdk = FakeLoginSDKClient()
    presenter = UIViewController()
    clientIDResult = .success("abc123")
    replies = []
    scheduler = ManualScheduler()
    uptime = 1000
    presentingModal = false
    coordinator = SignInCoordinator(
      sdk: sdk,
      clientID: { [unowned self] in try self.clientIDResult.get() },
      viewController: { [unowned self] in self.presenter },
      scheduler: scheduler,
      now: { [unowned self] in self.uptime },
      isPresentingModal: { [unowned self] _ in self.presentingModal })
  }

  private func signIn(webOnly: Bool = false) {
    coordinator.signIn(webOnly: webOnly) { [unowned self] in self.replies.append($0 as NSDictionary) }
  }

  private let tokens = LoginTokens(token: "tok", jwt: "jwt")
  private let success: NSDictionary = ["status": "success", "token": "tok", "jwt": "jwt"]

  private func cancelled(_ reason: String) -> NSDictionary {
    ["status": "cancelled", "reason": reason]
  }

  // MARK: Happy path

  func testSignInDropsTheCachedResultThenAuthorizesAndRepliesWithTheTokens() {
    signIn()

    XCTAssertEqual(sdk.calls, ["activate(abc123)", "logout", "authorize"])
    XCTAssertEqual(sdk.authorizations.first?.clientID, "abc123")
    XCTAssertTrue(replies.isEmpty, "must wait for the SDK")
    XCTAssertTrue(coordinator.isSigningIn)

    sdk.complete(.success(tokens))

    XCTAssertEqual(replies, [success])
    XCTAssertFalse(coordinator.isSigningIn)
  }

  func testWebOnlyFlagReachesTheSDK() {
    signIn(webOnly: true)
    sdk.complete(.success(tokens))
    signIn(webOnly: false)

    XCTAssertEqual(sdk.authorizations.map(\.webOnly), [true, false])
  }

  func testAResultDeliveredSynchronouslyIsHandled() {
    sdk.synchronousResult = .success(tokens)

    signIn()

    XCTAssertEqual(replies, [success])
    XCTAssertFalse(coordinator.isSigningIn)
  }

  // MARK: Refusals before the SDK is involved

  func testSecondSignInIsBusyAndTheFirstStillCompletes() {
    signIn()

    signIn()
    XCTAssertEqual(
      replies,
      [["status": "failure", "code": "busy", "message": "Another sign-in is in progress."]])
    XCTAssertEqual(sdk.authorizations.count, 1)

    sdk.complete(.success(tokens))
    XCTAssertEqual(replies.last, success)
  }

  func testMissingClientIDIsNotConfiguredAndLeavesTheSDKUntouched() {
    clientIDResult = .failure(ConfigurationError(message: "YAClientId is missing from Info.plist."))

    signIn()

    XCTAssertEqual(
      replies,
      [
        [
          "status": "failure", "code": "not_configured",
          "message": "YAClientId is missing from Info.plist.",
        ]
      ])
    XCTAssertTrue(sdk.calls.isEmpty)
    XCTAssertFalse(coordinator.isSigningIn)
  }

  func testNoViewControllerIsReportedAndLeavesTheSDKUntouched() {
    presenter = nil

    signIn()

    XCTAssertEqual(replies.first?["code"] as? String, "no_view_controller")
    XCTAssertTrue(sdk.calls.isEmpty)
  }

  // MARK: SDK errors

  func testActivationErrorAboutTheURLSchemeIsNotConfigured() {
    let message = "Couldn't find URL scheme in URL types."
    sdk.activateError = SDKFailure(underlying: NSError(domain: "sdk", code: 1), sdkMessage: message)

    signIn()

    XCTAssertEqual(
      replies, [["status": "failure", "code": "not_configured", "message": message]])
    XCTAssertEqual(sdk.calls, ["activate(abc123)"])
  }

  func testLogoutErrorIsAnSDKError() {
    sdk.logoutError = SDKFailure(underlying: NSError(domain: "sdk", code: 2), sdkMessage: "keychain")

    signIn()

    XCTAssertEqual(replies, [["status": "failure", "code": "sdk_error", "message": "keychain"]])
    XCTAssertFalse(sdk.calls.contains("authorize"))
  }

  func testAuthorizeErrorIsReportedAndDoesNotBlockTheNextSignIn() {
    sdk.authorizeError = SDKFailure(underlying: NSError(domain: "sdk", code: 3), sdkMessage: "boom")

    signIn()
    XCTAssertEqual(replies, [["status": "failure", "code": "sdk_error", "message": "boom"]])
    XCTAssertFalse(coordinator.isSigningIn)

    sdk.authorizeError = nil
    signIn()
    sdk.complete(.success(tokens))
    XCTAssertEqual(replies.last, success)
  }

  func testFailureFromTheSDKIsReported() {
    signIn()

    sdk.complete(
      .failure(SDKFailure(underlying: NSError(domain: "sdk", code: 4), sdkMessage: "server_error")))

    XCTAssertEqual(
      replies, [["status": "failure", "code": "sdk_error", "message": "server_error"]])
  }

  // MARK: Cancellation

  func testUserClosingTheBrowserIsAUserCancellation() {
    signIn()

    sdk.complete(
      .failure(
        SDKFailure(underlying: ASWebAuthenticationSessionError(.canceledLogin), sdkMessage: nil)))

    XCTAssertEqual(replies, [cancelled("user")])
  }

  func testCancelStopsTheAttemptAndRepliesByApp() {
    signIn()

    coordinator.cancel()

    XCTAssertEqual(sdk.cancelled, [sdk.authorizations[0].attempt])
    XCTAssertEqual(replies, [cancelled("byApp")])
    XCTAssertFalse(coordinator.isSigningIn)
  }

  func testCancelRepliesEvenWhenTheSDKStaysSilent() {
    sdk.completesOnCancel = false
    signIn()

    coordinator.cancel()

    XCTAssertEqual(replies, [cancelled("byApp")])
  }

  func testCancelWithAnotherReasonIsAttributedToIt() {
    signIn()

    coordinator.cancel(reason: .returnedWithoutResult)

    XCTAssertEqual(replies, [cancelled("returnedWithoutResult")])
  }

  func testCancelWithoutASignInDoesNothing() {
    coordinator.cancel()

    XCTAssertTrue(replies.isEmpty)
    XCTAssertTrue(sdk.cancelled.isEmpty)
  }

  // MARK: Return from the Yandex app without a result

  /// The app leaves for the Yandex app half a second after the sign-in
  /// started and then becomes active again.
  private func leaveForTheYandexAppAndReturn() {
    uptime += 0.5
    coordinator.applicationDidEnterBackground()
    uptime += 20
    coordinator.applicationDidBecomeActive()
  }

  func testReturningWithoutAResultCancelsTheSignInAfterTheGracePeriod() {
    signIn()

    leaveForTheYandexAppAndReturn()
    XCTAssertTrue(replies.isEmpty, "must wait for the callback URL first")

    scheduler.fireAll()

    XCTAssertEqual(sdk.cancelled, [sdk.authorizations[0].attempt])
    XCTAssertEqual(replies, [cancelled("returnedWithoutResult")])
    XCTAssertFalse(coordinator.isSigningIn)
  }

  func testReturningWithACallbackURLLetsTheSDKFinish() {
    signIn()
    leaveForTheYandexAppAndReturn()

    XCTAssertTrue(coordinator.handleOpenURL(URL(string: "yxabc123:///auth/finish?code=1")!))
    scheduler.fireAll()
    XCTAssertTrue(replies.isEmpty, "the SDK is exchanging the code for a token")
    XCTAssertTrue(sdk.cancelled.isEmpty)

    sdk.complete(.success(tokens))
    XCTAssertEqual(replies, [success])
  }

  func testAURLTheSDKDoesNotClaimDoesNotCalmTheWatchdog() {
    sdk.consumesURLs = false
    signIn()
    leaveForTheYandexAppAndReturn()

    XCTAssertFalse(coordinator.handleOpenURL(URL(string: "myapp://open")!))
    scheduler.fireAll()

    XCTAssertEqual(replies, [cancelled("returnedWithoutResult")])
  }

  func testAUniversalLinkCallbackAlsoCalmsTheWatchdog() {
    signIn()
    leaveForTheYandexAppAndReturn()

    XCTAssertTrue(
      coordinator.handleUserActivity(NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)))
    scheduler.fireAll()

    XCTAssertTrue(replies.isEmpty)
  }

  func testWebSignInIsNotCancelledWhenTheUserLeavesAndReturns() {
    signIn()

    // The in-app browser is on screen; the user leaves for a code from SMS.
    uptime += 15
    coordinator.applicationDidEnterBackground()
    uptime += 30
    coordinator.applicationDidBecomeActive()
    scheduler.fireAll()

    XCTAssertTrue(replies.isEmpty)
    XCTAssertTrue(sdk.cancelled.isEmpty)
    XCTAssertTrue(coordinator.isSigningIn)
  }

  func testSignInUIStillPresentedOnReturnIsNotCancelled() {
    signIn()
    presentingModal = true

    leaveForTheYandexAppAndReturn()
    scheduler.fireAll()

    XCTAssertTrue(replies.isEmpty)
    XCTAssertTrue(sdk.cancelled.isEmpty)
  }

  func testWebOnlySignInIsNeverWatched() {
    signIn(webOnly: true)

    leaveForTheYandexAppAndReturn()
    scheduler.fireAll()

    XCTAssertTrue(replies.isEmpty)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  func testAFinishedSignInLeavesNoTimerBehind() {
    signIn()
    leaveForTheYandexAppAndReturn()

    sdk.complete(.success(tokens))
    scheduler.fireAll()

    XCTAssertEqual(replies, [success])
    XCTAssertEqual(scheduler.pendingCount, 0)
    XCTAssertTrue(sdk.cancelled.isEmpty)
  }

  func testWatchdogCancellationRepliesEvenWhenTheSDKStaysSilent() {
    sdk.completesOnCancel = false
    signIn()

    leaveForTheYandexAppAndReturn()
    scheduler.fireAll()

    XCTAssertEqual(replies, [cancelled("returnedWithoutResult")])
  }

  func testLifecycleEventsWithoutASignInAreIgnored() {
    coordinator.applicationDidEnterBackground()
    coordinator.applicationDidBecomeActive()
    scheduler.fireAll()

    XCTAssertTrue(replies.isEmpty)
    XCTAssertTrue(scheduler.scheduledDelays.isEmpty)
  }

  // MARK: Exactly one reply

  func testASecondCompletionIsIgnored() {
    signIn()

    sdk.complete(.success(tokens))
    sdk.complete(.success(LoginTokens(token: "other", jwt: "other")))

    XCTAssertEqual(replies, [success])
  }

  func testALateCompletionOfACancelledAttemptDoesNotAffectTheNextSignIn() {
    sdk.completesOnCancel = false
    signIn()
    let stale = sdk.completions[0]
    coordinator.cancel()

    signIn()
    stale(.success(LoginTokens(token: "stale", jwt: "stale")))

    XCTAssertEqual(replies, [cancelled("byApp")], "the second sign-in must still be pending")
    sdk.complete(.success(tokens))
    XCTAssertEqual(replies.last, success)
  }

  // MARK: Callbacks

  func testCallbackURLReachesTheSDKOnlyWhileSigningIn() {
    let url = URL(string: "yxabc123:///auth/finish?code=1&state=2")!

    XCTAssertTrue(coordinator.handleOpenURL(url), "a stray callback is still consumed")
    XCTAssertTrue(sdk.handledURLs.isEmpty)

    signIn()
    XCTAssertTrue(coordinator.handleOpenURL(url))
    XCTAssertEqual(sdk.handledURLs, [url])
  }

  func testOtherURLsAreNotConsumedWithoutASignIn() {
    XCTAssertFalse(coordinator.handleOpenURL(URL(string: "myapp://open")!))
    XCTAssertFalse(coordinator.handleOpenURL(URL(string: "yxother:///auth/finish")!))
  }

  func testAStrayCallbackIsNotConsumedWhenTheClientIDIsNotConfigured() {
    clientIDResult = .failure(ConfigurationError(message: "missing"))

    XCTAssertFalse(coordinator.handleOpenURL(URL(string: "yxabc123:///auth/finish")!))
  }

  func testACallbackTheSDKRejectsIsConsumedButDoesNotCalmTheWatchdog() {
    sdk.consumesURLs = false
    signIn()
    leaveForTheYandexAppAndReturn()

    // For example a callback of an earlier attempt, with a state the SDK no
    // longer knows.
    XCTAssertTrue(coordinator.handleOpenURL(URL(string: "yxabc123:///auth/finish?state=old")!))
    scheduler.fireAll()

    XCTAssertEqual(replies, [cancelled("returnedWithoutResult")])
  }

  func testAStrayUniversalLinkCallbackIsConsumed() {
    let callback = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    callback.webpageURL = URL(string: "https://yxabc123.oauth.yandex.ru/auth/finish#state=1")
    let other = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    other.webpageURL = URL(string: "https://example.com/auth/finish")

    XCTAssertTrue(coordinator.handleUserActivity(callback))
    XCTAssertFalse(coordinator.handleUserActivity(other))
    XCTAssertFalse(sdk.calls.contains("handleUserActivity"))
  }

  func testCallbackURLTheSDKDoesNotClaimIsNotConsumed() {
    sdk.consumesURLs = false
    signIn()

    XCTAssertFalse(coordinator.handleOpenURL(URL(string: "myapp://open")!))
  }

  func testUserActivityIsForwardedOnlyWhileSigningIn() {
    let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)

    XCTAssertFalse(coordinator.handleUserActivity(activity))
    XCTAssertFalse(sdk.calls.contains("handleUserActivity"))

    signIn()
    XCTAssertTrue(coordinator.handleUserActivity(activity))
  }
}
