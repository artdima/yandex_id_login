import XCTest

@testable import yandex_id_login

final class CallbackURLTests: XCTestCase {

  private func matches(_ string: String) -> Bool {
    CallbackURL.matches(URL(string: string)!, clientID: "abc123")
  }

  func testTheSDKSchemeIsACallbackWhateverFollowsIt() {
    XCTAssertTrue(matches("yxabc123:///auth/finish?platform=ios&code=1&state=2"))
    XCTAssertTrue(matches("yxabc123://anything"))
    XCTAssertTrue(matches("YXABC123:///auth/finish"), "URL schemes are case-insensitive")
  }

  func testTheUniversalLinkFormIsACallback() {
    XCTAssertTrue(matches("https://yxabc123.oauth.yandex.ru/auth/finish#access_token=t"))
    XCTAssertTrue(matches("https://YXabc123.OAuth.Yandex.ru/auth/finish"))
  }

  func testOtherURLsAreNotCallbacks() {
    XCTAssertFalse(matches("myapp://open"))
    XCTAssertFalse(matches("yxother://auth/finish"), "another client ID")
    XCTAssertFalse(matches("yxabc1234:///auth/finish"), "a longer scheme with the same prefix")
    XCTAssertFalse(matches("https://yxabc123.oauth.yandex.ru/other"))
    XCTAssertFalse(matches("https://oauth.yandex.ru/auth/finish"))
    XCTAssertFalse(matches("http://yxabc123.oauth.yandex.ru/auth/finish"), "not HTTPS")
    XCTAssertFalse(matches("/auth/finish"), "no scheme")
  }
}
