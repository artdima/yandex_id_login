import Flutter
import UIKit
import XCTest

@testable import yandex_id_login

class RunnerTests: XCTestCase {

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
