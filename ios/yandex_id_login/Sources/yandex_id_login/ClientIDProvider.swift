import Foundation

/// The app's Info.plist lacks something the sign-in needs.
struct ConfigurationError: Error, Equatable {
  let message: String
}

/// Reads the Yandex OAuth client ID from the app's Info.plist.
struct ClientIDProvider {
  static let clientIDKey = "YAClientId"

  let info: [String: Any]

  init(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) {
    self.info = info
  }

  /// Returns the client ID, or throws a `ConfigurationError` that says what
  /// is missing: the ID itself or the `yx<client id>` URL scheme the Yandex
  /// app uses to return to this app.
  func clientID() throws -> String {
    let value = (info[Self.clientIDKey] as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard !value.isEmpty else {
      throw ConfigurationError(
        message: "\(Self.clientIDKey) is missing from Info.plist.")
    }

    let scheme = "yx" + value
    let urlTypes = info["CFBundleURLTypes"] as? [[String: Any]] ?? []
    let schemes = urlTypes.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
    guard schemes.contains(scheme) else {
      throw ConfigurationError(
        message: "The URL scheme \(scheme) is missing from CFBundleURLTypes in Info.plist.")
    }
    return value
  }
}
