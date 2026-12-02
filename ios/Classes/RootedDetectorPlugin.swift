import Flutter
import UIKit
// The vendored binary is still the FlyersGuard build; switch this import
// (and the two calls below) to RootedDetector once the XCFramework is
// rebuilt from rooted_detector_ios.
import FlyersGuard

/// Method-channel bridge over the prebuilt RootedDetector iOS SDK. Holds no
/// detection logic of its own -- calls are delegated to the vendored binary
/// XCFramework.
public class RootedDetectorPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "rooted_detector", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RootedDetectorPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getJailbreakCheckReport":
      DispatchQueue.global(qos: .userInitiated).async {
        let report = FlyersGuard.jailbreakCheckReport()
        DispatchQueue.main.async { result(report) }
      }
    case "isDeviceCompromised":
      DispatchQueue.global(qos: .userInitiated).async {
        let compromised = FlyersGuard.isDeviceCompromised()
        DispatchQueue.main.async { result(compromised) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
