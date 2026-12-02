## 0.3.0
- **Breaking:** renamed from `flyers_guard` to `rooted_detector`. Dart package `rooted_detector` (`import 'package:rooted_detector/rooted_detector.dart';`), entry class `RootedDetector`, method channel `rooted_detector`, plugin class `RootedDetectorPlugin` (Android package `com.flyerssoft.rooted_detector`).
- Android: re-vendored the native SDK as `com.flyerssoft:rooted-detector-android:1.2.0` (rebuilt from `rooted_detector_android`; public class `com.flyerssoft.rooteddetector.RootedDetector`).
- iOS: still vendors the existing `FlyersGuard.xcframework` until it is rebuilt from `rooted_detector_ios` on macOS; the Swift bridge keeps `import FlyersGuard` until then.

## 0.2.0
- Surface the native SDKs' new report fields (additive; existing fields unchanged):
  - Android `RootCheckReport`: `hardSignals` and `softSignals` — the verdict (`isRooted`) is now driven by hard signals only; soft signals are reported but do not decide it.
  - iOS `JailbreakCheckReport`: `isSimulator` (verdict is forced `false` on the Simulator) and `suspiciousUrlSchemesFound` (now probes `cydia`, `sileo`, `zbra`, `undecimus`).
- README updated: new fields, expanded iOS paths/schemes, Simulator behaviour, and the Android hard/soft distinction.
- Note: the new fields populate once the matching native binaries (Android AAR / iOS XCFramework carrying these fields) are re-vendored; against the current binaries they return safe defaults (empty lists / `false`).

## 0.1.0
- First feature release: Android root detection (6 checks) and iOS jailbreak detection (3 checks), shipped as a Dart bridge over prebuilt native binaries.
