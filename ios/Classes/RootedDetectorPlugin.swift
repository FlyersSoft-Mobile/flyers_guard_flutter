import Flutter
import UIKit
import RootedDetector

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
      RootedDetector.initialize(
        packageId: args["packageId"] as? String ?? "",
        clientId: args["clientId"] as? String ?? "",
        licenseKey: args["licenseKey"] as? String ?? ""
      ) { license in
        DispatchQueue.main.async { result(license) }
      }
    case "getJailbreakCheckReport":
      runOffMain(result) { try RootedDetector.jailbreakCheckReport() }
    case "isDeviceCompromised":
      runOffMain(result) { try RootedDetector.isDeviceCompromised() }
    case "recordError":
      let args = call.arguments as? [String: Any] ?? [:]
      RootedDetector.recordError(
        type: args["type"] as? String ?? "UnknownError",
        message: args["message"] as? String,
        stackTrace: args["stackTrace"] as? String,
        fatal: args["fatal"] as? Bool ?? false,
        source: args["source"] as? String ?? "flutter"
      )
      result(nil)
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
      } catch let error as RootedDetectorLicenseError {
        reply = FlutterError(code: RootedDetectorLicenseError.code, message: error.reason, details: error.reason)
      } catch {
        reply = FlutterError(code: "INTERNAL", message: error.localizedDescription, details: nil)
      }
      DispatchQueue.main.async { result(reply) }
    }
  }
}
