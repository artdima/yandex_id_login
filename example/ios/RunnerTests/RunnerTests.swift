import Flutter
import UIKit
import XCTest

@testable import yandex_id_login

class RunnerTests: XCTestCase {

  /// The plugin is written against the 3.4 line of YandexLoginSDK. When this
  /// fails after a dependency bump, re-check the error classification rules.
  func testLinksPinnedYandexLoginSDK() {
    XCTAssertTrue(
      YandexIdLoginPlugin.nativeSDKVersion.hasPrefix("3.4."),
      "unexpected YandexLoginSDK version \(YandexIdLoginPlugin.nativeSDKVersion)")
  }

  func testUnknownMethodIsNotImplemented() {
    let plugin = YandexIdLoginPlugin()
    let call = FlutterMethodCall(methodName: "unknown", arguments: nil)

    let replied = expectation(description: "result block must be called")
    plugin.handle(call) { result in
      XCTAssertTrue(result as AnyObject === FlutterMethodNotImplemented)
      replied.fulfill()
    }
    waitForExpectations(timeout: 1)
  }

}
