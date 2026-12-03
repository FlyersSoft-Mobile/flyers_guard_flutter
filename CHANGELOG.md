## 0.1.0

First release of `rooted_detector`: root (Android) and jailbreak (iOS) detection for Flutter apps, as a thin Dart bridge over prebuilt, obfuscated native SDKs.

### Detection
- **Android — root detection (6 checks):** su binaries, known root-manager apps, shell `su` execution, system properties (`ro.debuggable`, `ro.secure`, `ro.build.tags`), build fingerprint, and verified boot state. The verdict (`isRooted`) is decided by strong *hard* signals only; weaker *soft* signals are reported separately so a single heuristic cannot lock out a legitimate user.
- **iOS — jailbreak detection (3 checks):** jailbreak files and paths (including rootless `/var/jb`), sandbox escape, and jailbreak URL schemes (`cydia`, `sileo`, `zbra`, `undecimus`). On the iOS Simulator the verdict is always `false` and `isSimulator` is `true`.
- `RootedDetector.isDeviceRooted()` / `isDeviceJailbroken()` for a yes/no answer, and `getRootCheckReport()` / `getJailbreakCheckReport()` for the per-check breakdown.

### Licensing
- `RootedDetector.initialize(licenseId:, licenseKey:)` activates the license with the FlyersSoft license server once per app launch; every check is locked until it succeeds.
- `LicenseResult` reports `isValid`, `reason`, the client, project, license type and expiry. Checks throw `RootedDetectorLicenseException` while no valid license is held.
- Licenses are tied to the app's package name (Android) / bundle ID (iOS), including flavour suffixes.

### Crash reporting
- Native crashes (Android uncaught exceptions; iOS uncaught exceptions and fatal signals) are captured once `initialize` has been called and uploaded to the FlyersSoft crash log after the next valid activation. Existing crash reporters (for example Firebase Crashlytics) keep working.
- `RootedDetector.enableFlutterErrorReporting()` forwards uncaught Flutter/Dart errors; `RootedDetector.recordError(error, stackTrace, fatal:)` reports errors explicitly.

### Play Integrity (Android, optional)
- `RootedDetector.isDeviceCompromised(backendUrl:, projectNumber:)` adds a Google Play Integrity verdict, verified by your own backend, on top of the local checks. Fails open: if the verification step cannot complete, the local verdict is used.

### Platforms
- Android `minSdk 21`; bundles `rooted-detector-android` 1.5.0.
- iOS 12+; bundles `RootedDetector.xcframework` 0.4.0. Supports both Swift Package Manager and CocoaPods.
