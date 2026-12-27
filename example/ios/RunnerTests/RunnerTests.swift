import Flutter
import UIKit
import XCTest

@testable import yandex_id_login

/// Tests of the plugin class itself: method dispatch and callback forwarding.
class RunnerTests: XCTestCase {

  private var sdk: FakeLoginSDKClient!
  private var plugin: YandexIdLoginPlugin!
  private var results: [Any?]!
  private var scheduler: ManualScheduler!
  private var notifications: NotificationCenter!

  override func setUp() {
    super.setUp()
    sdk = FakeLoginSDKClient()
    let presenter = UIViewController()
    scheduler = ManualScheduler()
    notifications = NotificationCenter()
    plugin = YandexIdLoginPlugin(
      coordinator: SignInCoordinator(
        sdk: sdk, clientID: { "abc123" }, viewController: { presenter },
        scheduler: scheduler, isPresentingModal: { _ in false }),
      notificationCenter: notifications)
    results = []
  }

  private func call(_ method: String, _ arguments: Any? = nil) {
    plugin.handle(FlutterMethodCall(methodName: method, arguments: arguments)) {
      [unowned self] in self.results.append($0)
    }
  }

  /// The plugin is written against the 3.4 line of YandexLoginSDK. When this
  /// fails after a dependency bump, re-check the error classification rules.
  func testLinksPinnedYandexLoginSDK() {
    XCTAssertTrue(
      YandexIdLoginPlugin.nativeSDKVersion.hasPrefix("3.4."),
      "unexpected YandexLoginSDK version \(YandexIdLoginPlugin.nativeSDKVersion)")
  }

  func testUnknownMethodIsNotImplemented() {
    call("unknown")

    XCTAssertEqual(results.count, 1)
    XCTAssertTrue(results[0] as AnyObject === FlutterMethodNotImplemented)
  }

  func testCancelRepliesNil() {
    call("cancel")

    XCTAssertEqual(results.count, 1)
    XCTAssertNil(results[0])
    XCTAssertTrue(sdk.cancelled.isEmpty)
  }

  func testSignInParsesTheStrategyArgument() {
    let arguments: [Any?] = [
      ["strategy": "webOnly"], ["strategy": "appFirst"], nil, ["strategy": 7], "nonsense",
    ]
    for argument in arguments {
      call("signIn", argument)
      sdk.complete(.success(LoginTokens(token: "tok", jwt: "jwt")))
    }

    XCTAssertEqual(sdk.authorizations.map(\.webOnly), [true, false, false, false, false])
  }

  func testSignInRepliesWithTheEncodedOutcomeWhenTheSDKCompletes() {
    call("signIn", ["strategy": "appFirst"])
    XCTAssertTrue(results.isEmpty, "must wait for the SDK")

    sdk.complete(.success(LoginTokens(token: "tok", jwt: "jwt")))

    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(
      results[0] as? NSDictionary, ["status": "success", "token": "tok", "jwt": "jwt"])
  }

  func testCancelDuringSignInCompletesItAsCancelledByApp() {
    call("signIn")

    call("cancel")

    XCTAssertEqual(results.count, 2)
    XCTAssertEqual(results[0] as? NSDictionary, ["status": "cancelled", "reason": "byApp"])
    XCTAssertNil(results[1])
  }

  func testAppLifecycleNotificationsReachTheReturnWatchdog() {
    call("signIn")

    notifications.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
    notifications.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    scheduler.fireAll()

    XCTAssertEqual(results.count, 1)
    XCTAssertEqual(
      results[0] as? NSDictionary, ["status": "cancelled", "reason": "returnedWithoutResult"])
  }

  func testOpenURLIsForwardedToTheSDKOnlyWhileSigningIn() {
    let url = URL(string: "yxabc123:///auth/finish?code=1&state=2")!

    XCTAssertTrue(
      plugin.application(UIApplication.shared, open: url, options: [:]),
      "a stray callback is consumed")
    XCTAssertTrue(sdk.handledURLs.isEmpty)
    XCTAssertFalse(
      plugin.application(UIApplication.shared, open: URL(string: "myapp://open")!, options: [:]))

    call("signIn")
    XCTAssertTrue(plugin.application(UIApplication.shared, open: url, options: [:]))
    XCTAssertEqual(sdk.handledURLs, [url])
  }

  func testSceneConnectionWithoutACallbackIsLeftToOthers() throws {
    guard let scene = UIApplication.shared.connectedScenes.first else {
      throw XCTSkip("The test host has no connected scene.")
    }

    XCTAssertFalse(plugin.scene(scene, willConnectTo: scene.session, options: nil))
  }

  func testUserActivityIsForwardedToTheSDKOnlyWhileSigningIn() {
    let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)

    XCTAssertFalse(
      plugin.application(UIApplication.shared, continue: activity, restorationHandler: { _ in }))

    call("signIn")
    XCTAssertTrue(
      plugin.application(UIApplication.shared, continue: activity, restorationHandler: { _ in }))
  }
}
