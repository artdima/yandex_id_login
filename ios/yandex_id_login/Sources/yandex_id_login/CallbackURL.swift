import Foundation

/// Recognises the URLs the Yandex app and the browser use to return to this
/// app, whether or not a sign-in is waiting for them.
enum CallbackURL {
  /// True for `yx<client id>://…`, the URL scheme registered for the SDK
  /// alone, and for `https://yx<client id>.oauth.yandex.ru/auth/finish`, the
  /// universal-link form of the same callback.
  static func matches(_ url: URL, clientID: String) -> Bool {
    let own = ("yx" + clientID).lowercased()
    guard let scheme = url.scheme?.lowercased() else { return false }
    if scheme == own { return true }
    return scheme == "https"
      && url.host?.lowercased() == own + ".oauth.yandex.ru"
      && url.path == "/auth/finish"
  }
}
