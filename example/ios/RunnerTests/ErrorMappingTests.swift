import AuthenticationServices
import XCTest

@testable import yandex_id_login

final class ErrorMappingTests: XCTestCase {

  private func classify(
    _ error: Error, sdkMessage: String? = nil, pending: CancelReason? = nil
  ) -> WireResult {
    ErrorMapping.classify(
      SDKFailure(underlying: error, sdkMessage: sdkMessage), pendingCancelReason: pending)
  }

  private let generic = NSError(
    domain: "test", code: 7, userInfo: [NSLocalizedDescriptionKey: "generic failure"])

  // MARK: Cancellation

  func testURLErrorCancelledIsACancellation() {
    XCTAssertEqual(classify(URLError(.cancelled)), .cancelled(.user))
  }

  func testWebAuthenticationSessionCancelIsACancellation() {
    XCTAssertEqual(
      classify(ASWebAuthenticationSessionError(.canceledLogin)), .cancelled(.user))
  }

  func testSafariAuthenticationCancelIsACancellation() {
    let error = NSError(domain: "com.apple.SafariServices.Authentication", code: 1)

    XCTAssertEqual(classify(error), .cancelled(.user))
  }

  func testClosedWebViewIsACancellation() {
    let message = "User has closed the view controller that presented web authorization content."

    XCTAssertEqual(classify(generic, sdkMessage: message), .cancelled(.user))
  }

  func testAccessDeniedIsACancellation() {
    let message = "Got an error in response URL parameters.\n- error: access_denied"

    XCTAssertEqual(classify(generic, sdkMessage: message), .cancelled(.user))
  }

  func testCancellationIsAttributedToThePendingReason() {
    XCTAssertEqual(classify(URLError(.cancelled), pending: .byApp), .cancelled(.byApp))
    XCTAssertEqual(
      classify(URLError(.cancelled), pending: .returnedWithoutResult),
      .cancelled(.returnedWithoutResult))
  }

  func testCancellationIsRecognisedWithoutTheSDKWrapper() {
    XCTAssertEqual(
      ErrorMapping.classify(URLError(.cancelled), pendingCancelReason: nil), .cancelled(.user))
  }

  // MARK: Failures

  func testOtherURLErrorsAreNotCancellations() {
    guard case .failure(.sdkError, _) = classify(URLError(.timedOut)) else {
      return XCTFail("a timeout must be reported as an SDK error")
    }
  }

  func testOtherResponseErrorsAreNotCancellations() {
    let message = "Got an error in response URL parameters.\n- error: server_error"

    XCTAssertEqual(
      classify(generic, sdkMessage: message), .failure(.sdkError, message: message))
  }

  func testPendingReasonDoesNotTurnAFailureIntoACancellation() {
    XCTAssertEqual(
      classify(generic, pending: .byApp), .failure(.sdkError, message: "generic failure"))
  }

  func testACallbackURLQuotedByTheSDKLosesItsQuery() {
    let message = """
      URL is not related to SDK.
      - URL: yxabc123:///auth/finish?platform=ios&code=SECRETCODE&state=SECRETSTATE
      """

    guard case .failure(.sdkError, let reported?) = classify(generic, sdkMessage: message) else {
      return XCTFail("expected an SDK error")
    }
    XCTAssertFalse(reported.contains("SECRET"))
    XCTAssertTrue(reported.contains("URL is not related to SDK."))
    XCTAssertTrue(reported.contains("yxabc123:///auth/finish?<redacted>"))
  }

  func testRedactionCoversFragmentsAndLeavesPlainTextAlone() {
    XCTAssertEqual(
      ErrorMapping.redacted("see https://yxabc.oauth.yandex.ru/auth/finish#access_token=T now"),
      "see https://yxabc.oauth.yandex.ru/auth/finish?<redacted> now")
    XCTAssertEqual(
      ErrorMapping.redacted("Got an error in response URL parameters.\n- error: invalid_scope"),
      "Got an error in response URL parameters.\n- error: invalid_scope")
    XCTAssertEqual(ErrorMapping.redacted("HTTP 400: bad request"), "HTTP 400: bad request")
  }

  func testSDKMessageIsPreferredOverTheLocalizedDescription() {
    XCTAssertEqual(
      classify(generic, sdkMessage: "sdk says no"), .failure(.sdkError, message: "sdk says no"))
  }

  func testMissingURLSchemeReportedByTheSDKIsAConfigurationProblem() {
    let message = "Couldn't find URL scheme in URL types. In Info.plist file one of ..."

    XCTAssertEqual(
      classify(generic, sdkMessage: message), .failure(.notConfigured, message: message))
  }

  func testConfigurationErrorKeepsItsMessage() {
    XCTAssertEqual(
      ErrorMapping.classify(
        ConfigurationError(message: "YAClientId is missing from Info.plist."),
        pendingCancelReason: .byApp),
      .failure(.notConfigured, message: "YAClientId is missing from Info.plist."))
  }
}
