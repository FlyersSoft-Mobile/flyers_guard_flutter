## 0.5.0
- **Breaking:** licensing moved to the redesigned FlyersSoft licence database (`validate_license`). `RootedDetector.initialize(licenseId:, licenseKey:)` replaces `initialize(packageId:, clientId:, licenseKey:)`; the package code `PKG-FLYERS-DSC` is built into the SDKs.
- `LicenseResult` adds `licenseId`, `clientCode`, `projectCode`, `projectName` and `licenseType`; `clientId` is removed (use `clientCode`). New `reason` values: `package_mismatch`, `package_inactive`, `project_inactive`, `client_inactive`.
- Crash reports are uploaded with the license ID + key to the new `log_crash` (stored in `crash_reports`, linked to the license).
- Android: vendored AAR `rooted-detector-android` 1.5.0. iOS: vendored `RootedDetector.xcframework` 0.4.0.

## 0.4.0
- Crash reporting to the FlyersSoft crash log (Supabase `log_crash`, license-checked). Native crashes are captured automatically once `initialize` has been called (Android uncaught exceptions; iOS uncaught `NSException`s and fatal signals) and uploaded after the next valid `initialize`. Previously installed crash handlers are chained.
- New `RootedDetector.enableFlutterErrorReporting()` (forwards uncaught Flutter / Dart errors) and `RootedDetector.recordError(error, stackTrace, fatal:)`.
- Android: vendored AAR `rooted-detector-android` 1.4.0.
- iOS: vendored framework is now `RootedDetector.xcframework` 0.3.0 (built by the `rooted_detector_ios` CI); the bridge imports `RootedDetector`.

## 0.3.0
- **Breaking:** renamed from `flyers_guard` to `rooted_detector`. Dart package `rooted_detector` (`import 'package:rooted_detector/rooted_detector.dart';`), entry class `RootedDetector`, license exception `RootedDetectorLicenseException`, method channel `rooted_detector`, plugin class `RootedDetectorPlugin` (Android package `com.flyerssoft.rooted_detector`).
- Android: vendored AAR is now `com.flyerssoft:rooted-detector-android:1.3.0` (rebuilt from `rooted_detector_android`; public class `com.flyerssoft.rooteddetector.RootedDetector`).
- iOS: still vendors `FlyersGuard.xcframework` until it is re-vendored as `RootedDetector.xcframework` from `rooted_detector_ios`.

## 0.2.0
- **Breaking:** license validation, handled natively. Call `FlyersGuard.initialize(packageId:, clientId:, licenseKey:)` before any check; the credentials are passed to the native SDKs, which validate them against the FlyersSoft license server (`validate_package` RPC) and return a `LicenseResult`. Until a valid license is held, every check throws `FlyersGuardLicenseException` (native error code `LICENSE_INVALID`).
- Android: vendored AAR updated to `flyers-guard-android` 1.3.0 (adds `FlyersGuard.initialize` and the license gate).
- iOS: requires `FlyersGuard.xcframework` 0.2.0 (adds `FlyersGuard.initialize` and the license gate).
- Surface the native SDKs' new report fields (additive; existing fields unchanged):
  - Android `RootCheckReport`: `hardSignals` and `softSignals` — the verdict (`isRooted`) is now driven by hard signals only; soft signals are reported but do not decide it.
  - iOS `JailbreakCheckReport`: `isSimulator` (verdict is forced `false` on the Simulator) and `suspiciousUrlSchemesFound` (now probes `cydia`, `sileo`, `zbra`, `undecimus`).
- README rewritten as a client integration guide: license activation, new fields, expanded iOS paths/schemes, Simulator behaviour, and the Android hard/soft distinction.
- The new report fields are populated by the re-vendored native binaries above.

## 0.1.0
- First feature release: Android root detection (6 checks) and iOS jailbreak detection (3 checks), shipped as a Dart bridge over prebuilt native binaries.
