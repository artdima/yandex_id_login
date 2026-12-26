import XCTest

@testable import yandex_id_login

final class WireResultTests: XCTestCase {

  func testSuccessCarriesTokenAndJWT() {
    XCTAssertEqual(
      WireResult.success(token: "tok", jwt: "jwt").dictionary as NSDictionary,
      ["status": "success", "token": "tok", "jwt": "jwt"])
  }

  func testSuccessOmitsAnAbsentOrEmptyJWT() {
    XCTAssertEqual(
      WireResult.success(token: "tok", jwt: nil).dictionary as NSDictionary,
      ["status": "success", "token": "tok"])
    XCTAssertEqual(
      WireResult.success(token: "tok", jwt: "").dictionary as NSDictionary,
      ["status": "success", "token": "tok"])
  }

  func testCancelledCarriesEveryReasonOfTheProtocol() {
    let expected: [CancelReason: String] = [
      .user: "user",
      .returnedWithoutResult: "returnedWithoutResult",
      .byApp: "byApp",
    ]
    for (reason, wire) in expected {
      XCTAssertEqual(
        WireResult.cancelled(reason).dictionary as NSDictionary,
        ["status": "cancelled", "reason": wire])
    }
  }

  func testFailureCarriesEveryCodeOfTheProtocol() {
    let expected: [FailureCode: String] = [
      .busy: "busy",
      .notConfigured: "not_configured",
      .noViewController: "no_view_controller",
      .sdkError: "sdk_error",
    ]
    for (code, wire) in expected {
      XCTAssertEqual(
        WireResult.failure(code, message: "why").dictionary as NSDictionary,
        ["status": "failure", "code": wire, "message": "why"])
    }
  }

  func testFailureOmitsAnAbsentMessage() {
    XCTAssertEqual(
      WireResult.failure(.busy, message: nil).dictionary as NSDictionary,
      ["status": "failure", "code": "busy"])
  }

  func testChannelNameMatchesTheDartSide() {
    XCTAssertEqual(WireResult.channelName, "yandex_id_login")
  }
}
