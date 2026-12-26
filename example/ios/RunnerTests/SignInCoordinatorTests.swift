import AuthenticationServices
import XCTest

@testable import yandex_id_login

final class SignInCoordinatorTests: XCTestCase {

  private var sdk: FakeLoginSDKClient!
  private var presenter: UIViewController?
  private var clientIDResult: Result<String, Error>!
  private var replies: [NSDictionary]!
  private var coordinator: SignInCoordinator!

  override func setUp() {
    super.setUp()
    sdk = FakeLoginSDKClient()
    presenter = UIViewController()
    clientIDResult = .success("abc123")
    replies = []
    coordinator = SignInCoordinator(
      sdk: sdk,
      clientID: { [unowned self] in try self.clientIDResult.get() },
      viewController: { [unowned self] in self.presenter })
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

  func testCallbackURLIsForwardedOnlyWhileSigningIn() {
    let url = URL(string: "yxabc123:///auth/finish?code=1&state=2")!

    XCTAssertFalse(coordinator.handleOpenURL(url))
    XCTAssertTrue(sdk.handledURLs.isEmpty)

    signIn()
    XCTAssertTrue(coordinator.handleOpenURL(url))
    XCTAssertEqual(sdk.handledURLs, [url])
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
