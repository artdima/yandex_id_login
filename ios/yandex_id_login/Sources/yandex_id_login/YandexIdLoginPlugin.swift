import Flutter
import UIKit
import YandexLoginSDK

/// Flutter plugin entry point for Yandex ID sign-in on iOS.
public class YandexIdLoginPlugin: NSObject, FlutterPlugin {
  static let channelName = "yandex_id_login"

  /// Version of the bundled YandexLoginSDK, for diagnostics and tests.
  static var nativeSDKVersion: String { YandexLoginSDK.version }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName, binaryMessenger: registrar.messenger())
    let instance = YandexIdLoginPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    result(FlutterMethodNotImplemented)
  }
}
