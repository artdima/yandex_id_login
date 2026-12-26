import XCTest

@testable import yandex_id_login

final class ClientIDProviderTests: XCTestCase {

  private func info(clientID: Any?, schemes: [[String]] = []) -> [String: Any] {
    var info: [String: Any] = [
      "CFBundleURLTypes": schemes.map { ["CFBundleURLSchemes": $0] }
    ]
    if let clientID {
      info["YAClientId"] = clientID
    }
    return info
  }

  private func assertNotConfigured(
    _ info: [String: Any], mentions fragment: String,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertThrowsError(try ClientIDProvider(info: info).clientID(), file: file, line: line) {
      error in
      guard let error = error as? ConfigurationError else {
        return XCTFail("unexpected error \(error)", file: file, line: line)
      }
      XCTAssertTrue(
        error.message.contains(fragment), "\(error.message) must mention \(fragment)",
        file: file, line: line)
    }
  }

  func testReturnsTheClientIDWhenItsURLSchemeIsRegistered() throws {
    let provider = ClientIDProvider(info: info(clientID: "abc123", schemes: [["yxabc123"]]))

    XCTAssertEqual(try provider.clientID(), "abc123")
  }

  func testFindsTheSchemeAmongSeveralURLTypes() throws {
    let provider = ClientIDProvider(
      info: info(clientID: "abc123", schemes: [["myapp"], ["other", "yxabc123"]]))

    XCTAssertEqual(try provider.clientID(), "abc123")
  }

  func testTrimsWhitespaceAroundTheClientID() throws {
    let provider = ClientIDProvider(info: info(clientID: " abc123\n", schemes: [["yxabc123"]]))

    XCTAssertEqual(try provider.clientID(), "abc123")
  }

  func testMissingClientIDIsReported() {
    assertNotConfigured(info(clientID: nil, schemes: [["yxabc123"]]), mentions: "YAClientId")
  }

  func testEmptyOrBlankClientIDIsReported() {
    assertNotConfigured(info(clientID: "", schemes: [["yx"]]), mentions: "YAClientId")
    assertNotConfigured(info(clientID: "   ", schemes: [["yx"]]), mentions: "YAClientId")
  }

  func testClientIDOfTheWrongTypeIsReported() {
    assertNotConfigured(info(clientID: 42, schemes: [["yx42"]]), mentions: "YAClientId")
  }

  func testMissingURLSchemeIsReportedByName() {
    assertNotConfigured(info(clientID: "abc123", schemes: [["myapp"]]), mentions: "yxabc123")
    assertNotConfigured(["YAClientId": "abc123"], mentions: "yxabc123")
  }
}
