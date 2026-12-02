/// Thin Dart bridge over the prebuilt RootedDetector native SDKs (an Android AAR
/// and an iOS XCFramework).
///
/// This file contains **no detection logic**. Every check, every verdict and
/// the Play Integrity flow run inside the compiled binaries; the classes here
/// only forward method-channel calls and expose the booleans the native side
/// already decided.
library rooted_detector;

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails, FlutterExceptionHandler;
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('rooted_detector');

/// Error code the native SDKs use when no valid license is held.
const String _licenseErrorCode = 'LICENSE_INVALID';

/// Result of validating a license ID + license key. Decided by the native
/// SDK, which calls the FlyersSoft license server (`validate_license`).
class LicenseResult {
  const LicenseResult._(this._m);
  final Map<dynamic, dynamic> _m;

  /// `true` when the license server accepted the license.
  bool get isValid => _m['isValid'] as bool? ?? false;

  /// Why validation failed, when [isValid] is `false`. One of
  /// `invalid_credentials`, `package_mismatch`, `package_inactive`,
  /// `revoked`, `expired`, `project_inactive`, `client_inactive`,
  /// `app_not_allowed`, `network_error`, `server_error`.
  String? get reason => _m['reason'] as String?;

  /// The license ID that was validated.
  String? get licenseId => _m['licenseId'] as String?;

  /// The client name registered for this license.
  String? get clientName => _m['clientName'] as String?;

  /// The client code registered for this license.
  String? get clientCode => _m['clientCode'] as String?;

  /// The project code the license belongs to.
  String? get projectCode => _m['projectCode'] as String?;

  /// The project name the license belongs to.
  String? get projectName => _m['projectName'] as String?;

  /// `trial`, `subscription` or `lifetime`.
  String? get licenseType => _m['licenseType'] as String?;

  /// When the license expires, or `null` if it never does.
  DateTime? get expiresAt {
    final raw = _m['expiresAt'] as String?;
    return raw == null ? null : DateTime.tryParse(raw);
  }

  @override
  String toString() => isValid
      ? 'LicenseResult(valid, client: $clientName ($clientCode), project: $projectCode, '
          'type: $licenseType, expiresAt: $expiresAt)'
      : 'LicenseResult(invalid, reason: $reason)';
}

/// Thrown by the RootedDetector checks when [RootedDetector.initialize] has not
/// been called or did not confirm a valid license.
class RootedDetectorLicenseException implements Exception {
  const RootedDetectorLicenseException(this.reason);

  /// `not_initialized`, or the [LicenseResult.reason] of the failed check.
  final String reason;

  @override
  String toString() => 'RootedDetectorLicenseException: $reason';
}

/// Invokes a native check, converting the native `LICENSE_INVALID` error
/// into a [RootedDetectorLicenseException].
Future<T?> _invokeCheck<T>(String method, [Map<String, dynamic>? arguments]) async {
  try {
    return await _channel.invokeMethod<T>(method, arguments);
  } on PlatformException catch (e) {
    if (e.code == _licenseErrorCode) {
      throw RootedDetectorLicenseException(e.message ?? 'invalid_credentials');
    }
    rethrow;
  }
}

/// Android system-property findings (values and verdicts decided natively).
class SystemPropertiesFindings {
  const SystemPropertiesFindings._(this._m);
  final Map<dynamic, dynamic> _m;

  String get roDebuggable => _m['roDebuggable'] as String? ?? '';
  String get roSecure => _m['roSecure'] as String? ?? '';
  String get roBuildTags => _m['roBuildTags'] as String? ?? '';
  bool get isDebuggable => _m['isDebuggable'] as bool? ?? false;
  bool get isInsecureShell => _m['isInsecureShell'] as bool? ?? false;
  bool get hasTestKeys => _m['hasTestKeys'] as bool? ?? false;
  bool get isSuspicious => _m['isSuspicious'] as bool? ?? false;
}

/// Android build/fingerprint findings (values and verdicts decided natively).
class BuildFingerprintFindings {
  const BuildFingerprintFindings._(this._m);
  final Map<dynamic, dynamic> _m;

  String get tags => _m['tags'] as String? ?? '';
  String get type => _m['type'] as String? ?? '';
  String get fingerprint => _m['fingerprint'] as String? ?? '';
  bool get hasTestKeys => _m['hasTestKeys'] as bool? ?? false;
  bool get isDebugBuildType => _m['isDebugBuildType'] as bool? ?? false;
  bool get hasSuspiciousFingerprint => _m['hasSuspiciousFingerprint'] as bool? ?? false;
  bool get isSuspicious => _m['isSuspicious'] as bool? ?? false;
}

/// Hardware-backed verified boot state (verdict decided natively).
class VerifiedBootState {
  const VerifiedBootState._(this._m);
  final Map<dynamic, dynamic> _m;

  String get name => _m['name'] as String? ?? 'unknown';
  bool get isSuspicious => _m['isSuspicious'] as bool? ?? false;
}

/// Android root-check result. A read-only view over the native report map.
class RootCheckReport {
  const RootCheckReport._(this._m);
  final Map<dynamic, dynamic> _m;

  bool get isRooted => _m['isRooted'] as bool? ?? false;

  /// Names of the *hard* signals that fired — strong, low-false-positive
  /// evidence; any one of these decides [isRooted]. Possible values:
  /// `suBinary`, `knownRootApp`, `testKeys`, `roDebuggable`, `verifiedBootRed`.
  List<String> get hardSignals =>
      List<String>.from(_m['hardSignals'] as List? ?? const []);

  /// Names of the *soft* signals that fired — weak/ambiguous heuristics that
  /// are reported but do **not** decide [isRooted] on their own. Possible
  /// values: `shellSu`, `roSecureZero`, `debugBuildType`,
  /// `suspiciousFingerprint`, `verifiedBootOrange`.
  List<String> get softSignals =>
      List<String>.from(_m['softSignals'] as List? ?? const []);

  bool get suBinaryFound => _m['suBinaryFound'] as bool? ?? false;
  List<String> get suBinaryPathsFound =>
      List<String>.from(_m['suBinaryPathsFound'] as List? ?? const []);
  bool get knownRootAppFound => _m['knownRootAppFound'] as bool? ?? false;
  List<String> get knownRootAppsFound =>
      List<String>.from(_m['knownRootAppsFound'] as List? ?? const []);
  bool get shellSuExecutable => _m['shellSuExecutable'] as bool? ?? false;
  SystemPropertiesFindings get systemProperties =>
      SystemPropertiesFindings._((_m['systemProperties'] as Map?) ?? const {});
  BuildFingerprintFindings get buildFingerprint =>
      BuildFingerprintFindings._((_m['buildFingerprint'] as Map?) ?? const {});
  VerifiedBootState get verifiedBootState =>
      VerifiedBootState._((_m['verifiedBootState'] as Map?) ?? const {});
}

/// iOS jailbreak-check result. A read-only view over the native report map.
class JailbreakCheckReport {
  const JailbreakCheckReport._(this._m);
  final Map<dynamic, dynamic> _m;

  bool get isJailbroken => _m['isJailbroken'] as bool? ?? false;

  /// `true` when running in the iOS Simulator. The file-path check matches
  /// host-Mac binaries there, so [isJailbroken] is forced to `false` on the
  /// Simulator — use this flag to tell "clean device" from "Simulator".
  bool get isSimulator => _m['isSimulator'] as bool? ?? false;

  bool get suspiciousPathFound => _m['suspiciousPathFound'] as bool? ?? false;
  List<String> get suspiciousPathsFound =>
      List<String>.from(_m['suspiciousPathsFound'] as List? ?? const []);
  bool get sandboxWriteViolationFound => _m['sandboxWriteViolationFound'] as bool? ?? false;
  bool get cydiaUrlSchemeRegistered => _m['cydiaUrlSchemeRegistered'] as bool? ?? false;

  /// The jailbreak URL schemes that were openable (a subset of `cydia`,
  /// `sileo`, `zbra`, `undecimus`). Non-empty only when the host app declares
  /// them in `LSApplicationQueriesSchemes`. [cydiaUrlSchemeRegistered] is
  /// `true` when this is non-empty.
  List<String> get suspiciousUrlSchemesFound =>
      List<String>.from(_m['suspiciousUrlSchemesFound'] as List? ?? const []);
}

/// Entry point. Pure pass-through to the native binaries.
///
/// Call [initialize] with the license ID and license key you were issued
/// before using any check. The native SDK validates the license and,
/// until it confirms a valid one, every check throws
/// [RootedDetectorLicenseException].
class RootedDetector {
  RootedDetector._();

  static LicenseResult? _license;

  /// The result of the last [initialize] call, or `null` if never called.
  static LicenseResult? get license => _license;

  /// Validates [licenseId] (a UUID) and [licenseKey] with the FlyersSoft
  /// license server (natively, in the Android AAR / iOS XCFramework). The
  /// license must be for this SDK's package, and this app's package name
  /// (Android) / bundle ID (iOS), including any flavor suffix, must be
  /// registered for the license's project.
  ///
  /// Never throws for a rejected license; check [LicenseResult.isValid].
  /// Calling it again re-validates (for example after a `network_error`).
  static Future<LicenseResult> initialize({
    required String licenseId,
    required String licenseKey,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('initialize', {
      'licenseId': licenseId,
      'licenseKey': licenseKey,
    });
    return _license = LicenseResult._(result ?? const {'reason': 'server_error'});
  }

  /// Android: the full root-check report, decided natively.
  ///
  /// Throws [RootedDetectorLicenseException] without a valid license.
  static Future<RootCheckReport> getRootCheckReport() async {
    final result = await _invokeCheck<Map<dynamic, dynamic>>('getRootCheckReport');
    return RootCheckReport._(result ?? const {});
  }

  /// Android: `true` if any local root signal fired.
  static Future<bool> isDeviceRooted() async => (await getRootCheckReport()).isRooted;

  /// iOS: the full jailbreak-check report, decided natively.
  ///
  /// Throws [RootedDetectorLicenseException] without a valid license.
  static Future<JailbreakCheckReport> getJailbreakCheckReport() async {
    final result = await _invokeCheck<Map<dynamic, dynamic>>('getJailbreakCheckReport');
    return JailbreakCheckReport._(result ?? const {});
  }

  /// iOS: `true` if any local jailbreak signal fired.
  static Future<bool> isDeviceJailbroken() async => (await getJailbreakCheckReport()).isJailbroken;

  /// Combined verdict, decided entirely by the native SDK. On Android it
  /// additionally verifies a Play Integrity token with [backendUrl] /
  /// [projectNumber]; on iOS those are ignored and the jailbreak verdict is
  /// returned. Fail-open on the server step.
  ///
  /// Throws [RootedDetectorLicenseException] without a valid license.
  static Future<bool> isDeviceCompromised({String? backendUrl, String? projectNumber}) async {
    final result = await _invokeCheck<bool>('isDeviceCompromised', {
      'backendUrl': backendUrl ?? '',
      'projectNumber': projectNumber ?? '',
    });
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // Crash reporting
  //
  // Native crashes (Android uncaught exceptions; iOS uncaught NSExceptions and
  // fatal signals) are captured by the native SDKs automatically once
  // [initialize] has been called, and uploaded to the FlyersSoft crash log
  // while a valid license is held. Dart errors do not crash the process, so
  // they are only reported if you forward them -- see
  // [enableFlutterErrorReporting] and [recordError].
  // ---------------------------------------------------------------------------

  static bool _flutterErrorReportingEnabled = false;

  /// Reports uncaught Flutter framework errors ([FlutterError.onError]) and
  /// uncaught asynchronous Dart errors ([PlatformDispatcher.onError]) to the
  /// FlyersSoft crash log. Handlers that were already installed (for example
  /// Firebase Crashlytics) are still called. Call once, after
  /// `WidgetsFlutterBinding.ensureInitialized()`; later calls do nothing.
  static void enableFlutterErrorReporting() {
    if (_flutterErrorReportingEnabled) return;
    _flutterErrorReportingEnabled = true;

    final FlutterExceptionHandler? previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      recordError(details.exception, details.stack);
      if (previousFlutterHandler != null) {
        previousFlutterHandler(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    final dispatcher = PlatformDispatcher.instance;
    final previousDispatcherHandler = dispatcher.onError;
    dispatcher.onError = (Object error, StackTrace stack) {
      recordError(error, stack);
      return previousDispatcherHandler?.call(error, stack) ?? false;
    };
  }

  /// Records [error] as a crash report in the FlyersSoft crash log. The
  /// report is stored natively and uploaded while a valid license is held,
  /// so it is not lost if the app is offline or not yet licensed. Set
  /// [fatal] if the error ended the session. Never throws.
  static Future<void> recordError(Object error, StackTrace? stackTrace, {bool fatal = false}) async {
    try {
      await _channel.invokeMethod<void>('recordError', <String, Object?>{
        'type': error.runtimeType.toString(),
        'message': error.toString(),
        'stackTrace': stackTrace?.toString(),
        'fatal': fatal,
        'source': 'flutter',
      });
    } catch (_) {
      // Reporting must never throw into the app.
    }
  }
}
