import Flutter
import UIKit
import FlyersGuard  // interim: vendored binary not yet rebuilt as RootedDetector

/// Method-channel bridge over the prebuilt RootedDetector iOS SDK. Holds no
/// detection or license logic of its own -- calls are delegated to the
/// vendored binary XCFramework, which validates the license and gates the
/// checks natively.
public class RootedDetectorPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "rooted_detector", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(RootedDetectorPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "initialize":
      let args = call.arguments as? [String: Any] ?? [:]
      FlyersGuard.initialize(
        packageId: args["packageId"] as? String ?? "",
        clientId: args["clientId"] as? String ?? "",
        licenseKey: args["licenseKey"] as? String ?? ""
      ) { license in
        DispatchQueue.main.async { result(license) }
      }
    case "getJailbreakCheckReport":
      runOffMain(result) { try FlyersGuard.jailbreakCheckReport() }
    case "isDeviceCompromised":
      runOffMain(result) { try FlyersGuard.isDeviceCompromised() }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Runs `block` off the main thread and replies on the main thread,
  /// mapping a license failure to the `LICENSE_INVALID` error code.
  private func runOffMain(_ result: @escaping FlutterResult, _ block: @escaping () throws -> Any) {
    DispatchQueue.global(qos: .userInitiated).async {
      let reply: Any
      do {
        reply = try block()
      } catch let error as FlyersGuardLicenseError {
        reply = FlutterError(code: FlyersGuardLicenseError.code, message: error.reason, details: error.reason)
      } catch {
        reply = FlutterError(code: "INTERNAL", message: error.localizedDescription, details: nil)
      }
      DispatchQueue.main.async { result(reply) }
    }
  }
}
