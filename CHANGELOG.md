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
