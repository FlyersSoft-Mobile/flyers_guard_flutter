# rooted_detector

A Flutter plugin that tells your app whether the device it is running on is
**rooted** (Android) or **jailbroken** (iOS).

Root/jailbreak removes the restrictions the operating system normally enforces,
so a compromised device can read another app's private data, bypass security
controls, or tamper with your app at runtime. `rooted_detector` runs a set of
on-device checks and gives you a clear verdict plus a per-check breakdown, so
your app can decide how to react (for example, warn the user or block
sensitive features).

`rooted_detector` is a **licensed** package: it works only after your app has
been activated with the license credentials FlyersSoft issued to you. This
guide walks you through the whole integration.

## Contents

1. [Before you start: your license credentials](#1-before-you-start-your-license-credentials)
2. [Install the package](#2-install-the-package)
3. [Platform setup](#3-platform-setup)
4. [Activate your license](#4-activate-your-license)
5. [Run the security checks](#5-run-the-security-checks)
6. [Complete example](#6-complete-example)
7. [License reference](#7-license-reference)
8. [What the checks detect](#8-what-the-checks-detect)
9. [Crash reporting](#9-crash-reporting)
10. [API summary](#10-api-summary)
11. [Troubleshooting](#11-troubleshooting)
12. [Requirements](#12-requirements)

---

## 1. Before you start: your license credentials

When your license is issued, FlyersSoft gives you two values:

| Credential | Example | Notes |
|------------|---------|-------|
| **License ID** | `1dd2663b-d744-483f-9751-c3b66dab6fa6` (a UUID) | Identifies your license. |
| **License key** | `5d3577…` (48 hex characters) | Unique to the license. Shown **once** when it is issued — store it safely. |

The package (`PKG-FLYERS-DSC`) is built into this SDK; you don't pass it.

Your license belongs to one of your **projects**, and is:

- **trial**, **subscription** (both have an expiry date) or **lifetime**;
- **locked to your project's apps** — only the Android package names / iOS
  bundle IDs registered for the project can activate it. If your app has
  several flavours (for example `com.acme.app`, `com.acme.app.dev`,
  `com.acme.app.qa`), register **every** ID you ship, or the unregistered
  ones are rejected with `app_not_allowed`.

> Treat the license key like any other API secret: keep it out of public
> repositories and screenshots. If it leaks, ask FlyersSoft to revoke it and
> issue a new one.

---

## 2. Install the package

Add the dependency to your app's `pubspec.yaml`, pinned to the release tag
(`v0.2.0` is the first release with license support):

```yaml
dependencies:
  rooted_detector:
    git:
      url: https://github.com/FlyersSoft-Mobile/rooted_detector_flutter.git
      ref: v0.2.0
```

Then fetch it:

```bash
flutter pub get
```

The repository is private: the machine (and CI) running `flutter pub get` needs
GitHub access to it. FlyersSoft grants that access to your team.

---

## 3. Platform setup

### Android

Nothing to do. The plugin's native library, the `INTERNET` permission (used to
activate your license) and the package-visibility rules (used to detect known
root-manager apps on Android 11+) are merged into your app automatically.

### iOS

1. Minimum deployment target: **iOS 12**. Run `pod install` in `ios/` if your
   setup does not do it automatically.
2. For the URL-scheme check to work, declare the jailbreak schemes in
   `ios/Runner/Info.plist`:

   ```xml
   <key>LSApplicationQueriesSchemes</key>
   <array>
     <string>cydia</string>
     <string>sileo</string>
     <string>zbra</string>
     <string>undecimus</string>
   </array>
   ```

   Without these entries iOS always reports the schemes as unregistered, so
   that one check silently does nothing. The other checks still work.

---

## 4. Activate your license

Every check is locked until your license is activated. Activation is one call,
`RootedDetector.initialize`, made **once per app launch, before any check**.

### Step 1 — Keep your credentials in one place

Create a small config file in your app, for example `lib/license_config.dart`:

```dart
/// RootedDetector license credentials issued by FlyersSoft, injected at
/// build time so the key is not committed:
///   flutter run --dart-define=ROOTED_DETECTOR_LICENSE_ID=... \
///               --dart-define=ROOTED_DETECTOR_KEY=...
class LicenseConfig {
  LicenseConfig._();

  static const String licenseId = String.fromEnvironment('ROOTED_DETECTOR_LICENSE_ID');
  static const String licenseKey = String.fromEnvironment('ROOTED_DETECTOR_KEY');
}
```

### Step 2 — Call `initialize` before any check

```dart
import 'package:rooted_detector/rooted_detector.dart';

import 'license_config.dart';

final LicenseResult license = await RootedDetector.initialize(
  licenseId: LicenseConfig.licenseId,
  licenseKey: LicenseConfig.licenseKey,
);
```

`initialize` contacts the FlyersSoft license server, which checks the
license ID and key, that the license is for this package and still active,
and that your app's package name (Android) or bundle ID (iOS) is registered
for the license's project. It needs network access. It normally takes well
under a second, and gives up after about 20 seconds on a very slow network.

### Step 3 — Check the result

`initialize` never throws for a rejected license; it returns a `LicenseResult`:

```dart
if (license.isValid) {
  // Activated. The checks are now unlocked for the rest of this app session.
  print('Licensed to ${license.clientName} (${license.projectCode}, ${license.licenseType}), '
      'expires: ${license.expiresAt ?? 'never'}');
} else {
  // Not activated. license.reason says why (see the table below).
  print('License not valid: ${license.reason}');
}
```

| `license.reason` | What it means | What to do |
|------------------|---------------|------------|
| `invalid_credentials` | The license ID or key is wrong or empty, or the license ID is not a UUID. | Check both values against what FlyersSoft sent you. |
| `package_mismatch` | The license is for a different FlyersSoft package. | Use the license issued for this package. |
| `package_inactive` | This package has been deactivated by FlyersSoft. | Contact FlyersSoft. |
| `revoked` | Your license was revoked. | Contact FlyersSoft. |
| `expired` | Your license has passed its expiry date. | Contact FlyersSoft to renew it. |
| `project_inactive` | The project your license belongs to has been deactivated. | Contact FlyersSoft. |
| `client_inactive` | Your client account has been suspended. | Contact FlyersSoft. |
| `app_not_allowed` | This app's package name / bundle ID is not registered for the license's project. | Register this app ID (including flavour suffixes) with FlyersSoft. |
| `network_error` | The license server could not be reached (offline, timeout, blocked network). | Call `initialize` again later, for example when connectivity returns or the user taps "Retry". |
| `server_error` | The license server returned an unexpected response. | Retry later; contact FlyersSoft if it persists. |

### How long activation lasts

- The result is kept **in memory for the current app session**. Call
  `initialize` again on every app launch; nothing is cached across launches.
- Calling `initialize` again re-validates, and the **latest result wins** (a
  later `network_error` locks the checks again until a retry succeeds).
- `RootedDetector.license` returns the last result (or `null` if `initialize`
  has not been called yet), so other parts of your app can read it.

---

## 5. Run the security checks

Once the license is valid, call the check for the platform you are on.
Android methods run on Android, iOS methods on iOS; guard them with
`Platform.isAndroid` / `Platform.isIOS` from `dart:io`.

```dart
import 'dart:io' show Platform;
import 'package:rooted_detector/rooted_detector.dart';

Future<bool> isDeviceCompromised() async {
  if (Platform.isAndroid) return RootedDetector.isDeviceRooted();
  if (Platform.isIOS) return RootedDetector.isDeviceJailbroken();
  return false;
}
```

### If the license is not active

Every check throws `RootedDetectorLicenseException` when `initialize` has not been
called, has not finished, or did not return a valid license. Its `reason` is
`not_initialized` or one of the reasons in the table above:

```dart
try {
  final rooted = await RootedDetector.isDeviceRooted();
  // ...
} on RootedDetectorLicenseException catch (e) {
  // e.reason: not_initialized | invalid_credentials | revoked | expired |
  //           app_not_allowed | network_error | server_error
}
```

> Always `await` `initialize` before the first check. Starting a check while
> activation is still in progress throws with `not_initialized`.

### Full per-check breakdown

Use the report objects when you want to know *which* check fired, for example
to show it to the user.

**Android**

```dart
final RootCheckReport report = await RootedDetector.getRootCheckReport();

report.isRooted;                              // overall verdict (hard signals only)
report.hardSignals;                           // e.g. [suBinary, testKeys] — these decide isRooted
report.softSignals;                           // e.g. [verifiedBootOrange] — reported, not deciding
report.suBinaryFound;                         // bool
report.suBinaryPathsFound;                    // e.g. [/system/bin/su]
report.knownRootAppFound;                     // bool
report.knownRootAppsFound;                    // e.g. [com.topjohnwu.magisk]
report.shellSuExecutable;                     // bool
report.systemProperties.isSuspicious;         // bool (ro.debuggable/ro.secure/tags)
report.buildFingerprint.isSuspicious;         // bool (TYPE/TAGS/FINGERPRINT)
report.verifiedBootState.name;                // "green" | "yellow" | "orange" | "red" | "unknown"
report.verifiedBootState.isSuspicious;        // true for orange / red
```

**iOS**

```dart
final JailbreakCheckReport report = await RootedDetector.getJailbreakCheckReport();

report.isJailbroken;                 // overall verdict (always false on the Simulator)
report.isSimulator;                  // bool — true in the iOS Simulator
report.suspiciousPathFound;          // bool
report.suspiciousPathsFound;         // e.g. [/Applications/Cydia.app]
report.sandboxWriteViolationFound;   // bool
report.cydiaUrlSchemeRegistered;     // bool
report.suspiciousUrlSchemesFound;    // e.g. [cydia, sileo]
```

---

## 6. Complete example

A minimal app that activates the license at startup, then runs the check for
the current platform and shows the outcome, with a retry button for when the
license could not be activated (for example while offline).

```dart
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:rooted_detector/rooted_detector.dart';

import 'license_config.dart';

void main() => runApp(const MaterialApp(home: SecurityCheckPage()));

class SecurityCheckPage extends StatefulWidget {
  const SecurityCheckPage({super.key});

  @override
  State<SecurityCheckPage> createState() => _SecurityCheckPageState();
}

class _SecurityCheckPageState extends State<SecurityCheckPage> {
  String _status = 'Checking…';

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() => _status = 'Checking…');

    // 1. Activate the license (once per launch; re-run until it is valid).
    if (RootedDetector.license?.isValid != true) {
      final license = await RootedDetector.initialize(
        licenseId: LicenseConfig.licenseId,
        licenseKey: LicenseConfig.licenseKey,
      );
      if (!mounted) return;
      if (!license.isValid) {
        setState(() => _status = 'License not valid: ${license.reason}');
        return;
      }
    }

    // 2. Run the check for this platform.
    try {
      final compromised = Platform.isIOS
          ? await RootedDetector.isDeviceJailbroken()
          : await RootedDetector.isDeviceRooted();
      if (!mounted) return;
      setState(() => _status = compromised
          ? 'This device is compromised.'
          : 'This device looks secure.');
    } on RootedDetectorLicenseException catch (e) {
      if (!mounted) return;
      setState(() => _status = 'License not valid: ${e.reason}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Device security')),
      body: Center(child: Text(_status)),
      floatingActionButton: FloatingActionButton(
        onPressed: _run,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
```

---

## 7. License reference

### `RootedDetector.initialize`

```dart
static Future<LicenseResult> initialize({
  required String licenseId,
  required String licenseKey,
})
```

Activates the license for the current app session and returns the result.
Never throws for a rejected license.

### `LicenseResult`

| Property | Type | Meaning |
|----------|------|---------|
| `isValid` | `bool` | `true` when the license was accepted and the checks are unlocked. |
| `reason` | `String?` | Why it was rejected, when `isValid` is `false` (see the table in step 3). |
| `licenseId` | `String?` | The license ID that was validated. |
| `clientName` | `String?` | The client name registered for your license. |
| `clientCode` | `String?` | Your client code. |
| `projectCode` | `String?` | The project the license belongs to. |
| `projectName` | `String?` | The project's name. |
| `licenseType` | `String?` | `trial`, `subscription` or `lifetime`. |
| `expiresAt` | `DateTime?` | When the license expires, or `null` if it never does. |

### `RootedDetectorLicenseException`

Thrown by every check while no valid license is active.

| Property | Type | Meaning |
|----------|------|---------|
| `reason` | `String` | `not_initialized`, or the `LicenseResult.reason` of the failed activation. |

### What is sent to the license server

Only the license ID, license key, the package code, and your app's package
name (Android) / bundle ID (iOS), over HTTPS. No device identifiers, user data or
check results are sent.

---

## 8. What the checks detect

### Android — root detection (6 checks)

| # | Check | What it looks at |
|---|-------|-------------------|
| 1 | SU binary existence | `su` program at `/system/bin/su`, `/xbin/su`, `/sbin/su` |
| 2 | Known root-manager apps | Magisk, SuperSU, KingRoot / KingoRoot package IDs |
| 3 | Shell `su` execution test | Tries to actually run `su` and gain elevated access |
| 4 | System properties | `ro.debuggable`, `ro.secure`, `ro.build.tags` |
| 5 | Build fingerprinting | `Build.TYPE`, `Build.TAGS`, `Build.FINGERPRINT` |
| 6 | Verified boot state | `ro.boot.verifiedbootstate` → green / yellow / orange / red |

### iOS — jailbreak detection (3 checks)

| # | Check | What it looks at |
|---|-------|-------------------|
| 1 | File & path detection | Jailbreak apps and tooling — Cydia / Sileo / Zebra, MobileSubstrate, rootless `/var/jb`, `sshd` / `ssh` / `bash`, apt dirs |
| 2 | Sandbox violation | Tries to write a file outside the app sandbox (`/private/jailbreak.test`) |
| 3 | Custom URL scheme probing | Whether a jailbreak handler (`cydia`, `sileo`, `zbra`, `undecimus`) is registered |

**The verdict.** On **iOS**, the device is reported as jailbroken if **any
single check** fires. On **Android**, the verdict (`isRooted`) is driven by
*hard* signals only (strong, low-false-positive evidence); *soft* signals
(weak/ambiguous heuristics) are reported separately so a single weak heuristic
can never lock out a legitimate user. A clean, unmodified retail device
returns `false` / empty for every check. On the iOS Simulator the verdict is
always `false` (see the Simulator note).

### What each value means

A normal, unmodified device returns `false` / empty / `green` for all of these.

**Android**

| Value | Meaning · suspicious when |
|-------|---------------------------|
| `isRooted` | Overall verdict — `true` if any **hard** signal fired. |
| `hardSignals` | The hard signals that fired (`suBinary`, `knownRootApp`, `testKeys`, `roDebuggable`, `verifiedBootRed`). Any one of these makes `isRooted` true. |
| `softSignals` | Weak/ambiguous signals that fired (`shellSu`, `roSecureZero`, `debugBuildType`, `suspiciousFingerprint`, `verifiedBootOrange`). Reported for your own policy; they do **not** set `isRooted` alone. |
| `suBinaryFound` / `suBinaryPathsFound` | The `su` (superuser) program exists on the device. Stock Android does not ship it. Suspicious when found. |
| `knownRootAppFound` / `knownRootAppsFound` | A root-manager app (Magisk, SuperSU, KingRoot…) is installed. |
| `shellSuExecutable` | The app could actually run `su` and gain root. Catches a hidden `su` that still works. |
| `systemProperties.isSuspicious` | OS build flags indicate a debug/insecure or custom-signed image (`ro.debuggable=1`, `ro.secure=0`, or `test-keys`). |
| `buildFingerprint.isSuspicious` | The build identity looks like a debug/engineering or non-official build (`userdebug`/`eng`, `test-keys`, `generic…`). |
| `verifiedBootState` | Boot-time integrity from the bootloader. `orange` (bootloader unlocked) and `red` (verification failed) are suspicious; `green`/`yellow` are fine. |

**iOS**

| Value | Meaning · suspicious when |
|-------|---------------------------|
| `isJailbroken` | Overall verdict — `true` if any check below fires. Always `false` on the Simulator. |
| `isSimulator` | `true` when running in the iOS Simulator. Lets you tell a genuinely clean device from a Simulator run. |
| `suspiciousPathFound` / `suspiciousPathsFound` | Files that exist only on jailbroken devices were found (Cydia / Sileo / Zebra, MobileSubstrate, rootless `/var/jb`, sshd…). |
| `sandboxWriteViolationFound` | The app could write outside its sandbox — iOS normally forbids this. A strong jailbreak signal. |
| `cydiaUrlSchemeRegistered` / `suspiciousUrlSchemesFound` | Something can open a jailbreak app-store scheme (`cydia`, `sileo`, `zbra`, `undecimus`). Requires the `Info.plist` entries above. |

> **iOS Simulator note:** on the Simulator the file-path check matches real
> host-Mac binaries (`/usr/sbin/sshd`, `/usr/bin/ssh`), because Simulator apps
> run as native macOS processes. To avoid a guaranteed false positive,
> `isJailbroken` is forced to `false` on the Simulator and `isSimulator` is set
> to `true` — the raw `suspiciousPathsFound` list is still populated. Always
> validate the "not jailbroken" path on a **real, non-jailbroken iPhone**.

---

## 9. Crash reporting

Once `initialize` has been called, crashes in your app are logged to the
FlyersSoft crash log, so FlyersSoft can see and fix problems on your users'
devices.

- **Native crashes are captured automatically:** uncaught Android
  exceptions, and on iOS uncaught `NSException`s and fatal signals (including
  Swift traps such as `fatalError` or a failed force unwrap).
- **Dart errors** do not crash the app, so they are only reported if you
  forward them. Do it in one line at startup:

  ```dart
  void main() {
    WidgetsFlutterBinding.ensureInitialized();
    RootedDetector.enableFlutterErrorReporting();
    runApp(const MyApp());
  }
  ```

  This reports uncaught Flutter framework errors (`FlutterError.onError`) and
  uncaught asynchronous errors (`PlatformDispatcher.onError`). Handlers you
  (or Firebase Crashlytics) installed before it are still called.
- **Report your own errors** with
  `RootedDetector.recordError(error, stackTrace, fatal: false)`.
- **When reports are sent:** a crash is saved on the device and uploaded
  after the next **valid** `initialize` (normally the next launch). Without a
  valid license nothing is uploaded; reports wait on the device (up to 20).
- **What is sent:** error type, message and stack trace, whether it was
  fatal, the thread, your app ID / version / build, OS version, device model
  and SDK version, plus your license credentials. No user identifiers.
- **App Store:** the iOS framework's privacy manifest declares *Crash Data*
  (not linked to the user, not used for tracking). Declare the same in your
  App Store privacy answers.

---

## 10. API summary

| Method | Platform | Returns | Needs an active license |
|--------|----------|---------|:-----------------------:|
| `RootedDetector.initialize(licenseId:, licenseKey:)` | Both | `Future<LicenseResult>` | — |
| `RootedDetector.license` | Both | `LicenseResult?` (last result) | — |
| `RootedDetector.isDeviceRooted()` | Android | `Future<bool>` | Yes |
| `RootedDetector.getRootCheckReport()` | Android | `Future<RootCheckReport>` | Yes |
| `RootedDetector.isDeviceJailbroken()` | iOS | `Future<bool>` | Yes |
| `RootedDetector.getJailbreakCheckReport()` | iOS | `Future<JailbreakCheckReport>` | Yes |
| `RootedDetector.enableFlutterErrorReporting()` | Both | `void` | No (uploads need one) |
| `RootedDetector.recordError(error, stackTrace, fatal:)` | Both | `Future<void>` | No (uploads need one) |

---

## 11. Troubleshooting

| Symptom | Likely cause and fix |
|---------|----------------------|
| `RootedDetectorLicenseException: not_initialized` | A check ran before `initialize` finished. `await RootedDetector.initialize(...)` first. |
| `invalid_credentials` | A typo or stray character in the license ID or key, or the two do not belong together. Copy them again from what FlyersSoft sent. |
| `app_not_allowed` on one build only | That build's app ID (for example a `.dev` or `.qa` flavour suffix) is not registered with your license. Send FlyersSoft the exact package name / bundle ID. |
| `network_error` | The device is offline, or a firewall/VPN/proxy blocks HTTPS to the license server. Retry once connected. |
| `MissingPluginException` | The app was not fully rebuilt after adding the package. Stop the app and run it again (hot reload is not enough); on iOS run `pod install`. |
| iOS URL-scheme check never fires | Add the `LSApplicationQueriesSchemes` entries from [iOS setup](#ios). |

For anything else, contact FlyersSoft with your **license ID** and the
`license.reason` you see. Never send your license key by email or chat.

---

## 12. Requirements

- Flutter `>= 3.10`, Dart `>= 3.0`
- Android `minSdk 21`
- iOS `12.0+`
- Network access when the license is activated (each app launch)
