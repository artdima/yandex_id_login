import XCTest

@testable import yandex_id_login

/// The adapter is a thin layer over the real SDK. These tests only cover
/// what is safe to exercise without a sign-in: callbacks the SDK must not
/// claim. The rest is verified by the build and by manual device checks.
final class YandexLoginSDKClientTests: XCTestCase {

  func testAURLThatIsNotASignInCallbackIsNotConsumed() {
    let client = YandexLoginSDKClient()

    XCTAssertFalse(client.handleOpenURL(URL(string: "https://example.com/path")!))
    XCTAssertFalse(client.handleOpenURL(URL(string: "myapp://open?x=1")!))
  }

  func testAUserActivityWithoutASignInCallbackIsNotConsumed() {
    let client = YandexLoginSDKClient()
    let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    activity.webpageURL = URL(string: "https://example.com/path")

    XCTAssertFalse(client.handleUserActivity(activity))
  }

  func testCancellingAnUnknownAttemptIsHarmless() {
    YandexLoginSDKClient().cancel(UUID())
  }
}
