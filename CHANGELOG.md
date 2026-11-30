## Unreleased
- **Breaking:** license validation, handled natively. Call `FlyersGuard.initialize(packageId:, clientId:, licenseKey:)` before any check; the credentials are passed to the native SDKs, which validate them against the FlyersSoft license server (`validate_package` RPC) and return a `LicenseResult`. Until a valid license is held, every check throws `FlyersGuardLicenseException` (native error code `LICENSE_INVALID`).
- Android: vendored AAR updated to `flyers-guard-android` 1.3.0 (adds `FlyersGuard.initialize` and the license gate).
- iOS: requires `FlyersGuard.xcframework` 0.2.0 (adds `FlyersGuard.initialize` and the license gate).

## 0.2.0
- Surface the native SDKs' new report fields (additive; existing fields unchanged):
  - Android `RootCheckReport`: `hardSignals` and `softSignals` — the verdict (`isRooted`) is now driven by hard signals only; soft signals are reported but do not decide it.
  - iOS `JailbreakCheckReport`: `isSimulator` (verdict is forced `false` on the Simulator) and `suspiciousUrlSchemesFound` (now probes `cydia`, `sileo`, `zbra`, `undecimus`).
- README updated: new fields, expanded iOS paths/schemes, Simulator behaviour, and the Android hard/soft distinction.
- Note: the new fields populate once the matching native binaries (Android AAR / iOS XCFramework carrying these fields) are re-vendored; against the current binaries they return safe defaults (empty lists / `false`).

## 0.1.0
- First feature release: Android root detection (6 checks) and iOS jailbreak detection (3 checks), shipped as a Dart bridge over prebuilt native binaries.
