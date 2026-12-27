import Flutter
import UIKit
import YandexLoginSDK

/// Flutter plugin entry point for Yandex ID sign-in on iOS.
public class YandexIdLoginPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  /// Version of the bundled YandexLoginSDK, for diagnostics and tests.
  static var nativeSDKVersion: String { YandexLoginSDK.version }

  private let coordinator: SignInCoordinator
  private var lifecycleObservers: [NSObjectProtocol] = []

  init(coordinator: SignInCoordinator, notificationCenter: NotificationCenter = .default) {
    self.coordinator = coordinator
    super.init()
    // The coordinator needs these to notice a return from the Yandex app
    // that brought no result.
    lifecycleObservers = [
      notificationCenter.addObserver(
        forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
      ) { [weak coordinator] _ in coordinator?.applicationDidEnterBackground() },
      notificationCenter.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { [weak coordinator] _ in coordinator?.applicationDidBecomeActive() },
    ]
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: WireResult.channelName, binaryMessenger: registrar.messenger())
    let clientIDProvider = ClientIDProvider()
    let instance = YandexIdLoginPlugin(
      coordinator: SignInCoordinator(
        sdk: YandexLoginSDKClient(),
        clientID: clientIDProvider.clientID,
        viewController: TopViewController.find))
    registrar.addMethodCallDelegate(instance, channel: channel)
    // The Yandex app and the browser return to this app with a URL. Both
    // lifecycles are covered: UIScene-based apps and classic app delegates.
    registrar.addApplicationDelegate(instance)
    registrar.addSceneDelegate(instance)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "signIn":
      let strategy = (call.arguments as? [String: Any])?["strategy"] as? String
      coordinator.signIn(webOnly: strategy == "webOnly") { reply in result(reply) }
    case "cancel":
      coordinator.cancel()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Application delegate callbacks

  public func application(
    _ application: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    coordinator.handleOpenURL(url)
  }

  public func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([Any]) -> Void
  ) -> Bool {
    coordinator.handleUserActivity(userActivity)
  }

  // MARK: Scene delegate callbacks

  public func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    // A sign-in callback can relaunch the app after iOS terminated it in the
    // background. That sign-in is gone; the URL must not become the app's
    // initial route.
    guard let options = connectionOptions else { return false }
    let hasCallbackURL = options.urlContexts.contains { coordinator.handleOpenURL($0.url) }
    let hasCallbackActivity = options.userActivities.contains {
      coordinator.handleUserActivity($0)
    }
    return hasCallbackURL || hasCallbackActivity
  }

  public func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) -> Bool {
    contexts.contains { coordinator.handleOpenURL($0.url) }
  }

  public func scene(_ scene: UIScene, continue userActivity: NSUserActivity) -> Bool {
    coordinator.handleUserActivity(userActivity)
  }
}

/// Finds the view controller the sign-in UI is presented from.
enum TopViewController {
  static func find() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    let window = scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
    var top = window?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
