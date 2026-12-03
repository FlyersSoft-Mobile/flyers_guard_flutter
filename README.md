# rooted_detector_flutter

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
10. [Play Integrity check (Android, optional)](#10-play-integrity-check-android-optional)
11. [API summary](#11-api-summary)
12. [Troubleshooting](#12-troubleshooting)
13. [Requirements](#13-requirements)
14. [For maintainers: updating the native SDKs](#14-for-maintainers-updating-the-native-sdks)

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
      ref: v0.1.0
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

1. Minimum deployment target: **iOS 12**. The plugin supports both **Swift
   Package Manager** (used automatically by current Flutter) and **CocoaPods**.
   With CocoaPods, run `pod install` in `ios/` if your setup does not do it
   automatically.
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

## 10. Play Integrity check (Android, optional)

The local checks in [section 8](#8-what-the-checks-detect) run on the device. This
optional, additional check asks **Google Play** whether the device and your app
can be trusted, and has **your own backend** make the final decision. It is
Android only; on iOS the same call returns the local jailbreak verdict and the
backend is not used.

### Why Play Integrity is needed

On-device checks are necessary but not sufficient on their own:

- **They can be hidden from.** Root tools such as Magisk (DenyList, Zygisk) and
  hooking frameworks (Frida, LSPosed) can hide `su`, root apps and system
  properties from a specific app, so a rooted device can pass every local check.
- **A verdict computed in the app can be patched.** An attacker can modify or
  repackage your APK so a check always returns "clean".
- **They can't tell whether *your* app is genuine.** A re-signed, modified copy
  of your app runs the same local checks.

Play Integrity closes these gaps:

| What it tells you | Why it matters |
|---|---|
| **Device integrity** — a genuine, certified Android device with an intact system (hardware-backed for `MEETS_STRONG_INTEGRITY`) | Catches rooted devices that hide from local checks, emulators and tampered system images. |
| **App integrity** — the exact binary Google Play distributed, signed with your key | Catches repackaged or modified copies of your app. |
| **Account details** — the app was installed or paid for through Play (optional) | Catches sideloaded or pirated installs. |

The verdict is **signed by Google** and **decoded and judged on your server**, so
it can't be forged or patched out on the device. Use it for sensitive flows —
login, payments, account changes — on top of the local checks.

### How it works

```
 App (this SDK)                       Google Play          Your backend                 Google API
 ──────────────                       ───────────          ────────────                 ──────────
 1. local root checks ── rooted? ──▶ return true (stop)
 2. payload = "<nonce>:<time ms>"
    requestHash = SHA-256(payload)
 3. request Integrity token ───────▶ signed token
 4. POST {backendUrl}/v1/device-integrity/verify ─────▶ 5. decode token ──────────▶ decodeIntegrityToken
    { integrity_token, request_payload }                 6. validate (your rules)  ◀── verdict JSON
 8. "REJECT" ──▶ true (compromised) ◀── 7. { "decision": "ALLOW" | "REJECT" }
    "ALLOW"  ──▶ false
```

The SDK (front end) already does steps 1–4 and 8: nonce generation, request-hash
binding, the token request (Standard API, with the token provider cached per
project) and the backend call. **You** provide the backend URL, the Cloud project
number, and the backend that does steps 5–7.

### Front end: what you pass

```dart
final compromised = await RootedDetector.isDeviceCompromised(
  backendUrl: 'https://api.yourcompany.com',   // your verification backend (https only)
  projectNumber: '123456789012',               // Google Cloud project NUMBER (not the ID)
);
```

| Parameter | What to pass |
|---|---|
| `backendUrl` | Base URL of your backend. **Must be `https://`**. The SDK appends `v1/device-integrity/verify` (a trailing `/` is optional). |
| `projectNumber` | The **numeric** project number of the Google Cloud project linked to your app in Play Console (Cloud Console → project dashboard → *Project number*). |

Behaviour:

- Needs a valid license (like every check) and must be called after `initialize`.
- If the local checks already find root, it returns `true` without contacting Google or your backend.
- Without `backendUrl` / `projectNumber`, only the local checks run.
- **Fail-open:** if the Play / backend step can't complete (offline, Google Play services missing or outdated, backend down or returns a non-2xx status, timeout), the result falls back to the local verdict, so a network problem never locks out a legitimate user. Only an explicit `"REJECT"` from your backend makes it `true`.
- A non-`https` `backendUrl` is never contacted; the call returns `false` (local verdict only, since local checks passed).
- It can take a few seconds (token up to 20 s, backend up to 15 s); show a progress indicator and don't call it on every screen.

### One-off setup (Google Play Console + Google Cloud)

1. **Google Cloud:** create (or pick) a project and **enable the Play Integrity API** (APIs & Services → Library → *Google Play Integrity API*). Note the **project number**.
2. **Play Console:** your app → **App integrity** page (under *Release* / *Test and release*) → *Play Integrity API* → **Link Cloud project** (the project from step 1).
3. **Service account:** in that Cloud project create a service account for your backend and store its JSON key in your backend's secret store (never in the app). Calls use the OAuth scope `https://www.googleapis.com/auth/playintegrity`.
4. **Testing:** verdicts are only meaningful for builds installed **from Google Play** (internal testing track is fine). Debug or sideloaded builds get `UNRECOGNIZED_VERSION` for app integrity, so your backend will reject them unless your policy allows that for test builds. To test reject paths, use the testing-responses option on the App integrity page for your test accounts.

### Back end: what you must build

Your backend owns the decision, so build it to **your company's security
standards** (hosting, authentication, logging, secret handling, data retention).
The SDK only fixes the request and response format below.

**Endpoint the SDK calls**

```http
POST {backendUrl}/v1/device-integrity/verify
Content-Type: application/json

{
  "integrity_token": "<token from Google Play>",
  "request_payload": "5f0c…e1a9:1764759600000"
}
```

`request_payload` is `<32 hex chars random nonce>:<device time in ms>`.

**Response it expects** (HTTP 2xx, JSON):

```json
{ "decision": "ALLOW" }
```

or

```json
{ "decision": "REJECT" }
```

Any other value is treated as allow. Non-2xx responses and bodies that aren't
JSON count as "could not verify" (fail-open). If your policy is that "can't
verify" must block, return `200 {"decision":"REJECT"}` rather than an error.

**Verification procedure** (steps 5–7)

1. **Validate the input:** both fields present; `request_payload` matches `^[0-9a-f]{32}:\d{13}$`.
2. **Decode the token** server-side with the service account:
   `POST https://playintegrity.googleapis.com/v1/{YOUR_PACKAGE_NAME}:decodeIntegrityToken` with body `{"integrity_token": "<token>"}`.
3. **Bind the token to this request:** `tokenPayloadExternal.requestDetails.requestHash` must equal the **lowercase hex SHA-256** of `request_payload` exactly as received.
4. **Check freshness:** `requestDetails.timestampMillis` (set by Google) is within your window (for example 5 minutes) of your server time. Don't rely on the time inside `request_payload`: it comes from the phone's clock, which can be wrong.
5. **Block replays:** store the nonce (the part before `:`) for longer than that window and reject any nonce you have already seen.
6. **Check the app:** `requestDetails.requestPackageName` is your package name; `appIntegrity.appRecognitionVerdict` is `PLAY_RECOGNIZED`; `appIntegrity.certificateSha256Digest` contains your app-signing certificate digest.
7. **Check the device:** `deviceIntegrity.deviceRecognitionVerdict` contains `MEETS_DEVICE_INTEGRITY` (or require `MEETS_STRONG_INTEGRITY` for high-risk flows).
8. **Optional, per your policy:** `accountDetails.appLicensingVerdict` is `LICENSED`; `environmentDetails` signals (for example `appAccessRiskVerdict`).
9. **Decide and respond** `ALLOW` / `REJECT`, and log the verdict per your norms (no personal data beyond what your policy allows).

**Reference implementation** (Node.js + Express; adapt to your stack and standards):

```js
// npm install express googleapis
const crypto = require('crypto');
const express = require('express');
const { google } = require('googleapis');

const PACKAGE_NAME = 'com.yourcompany.app';
const CERT_SHA256 = ['<your app-signing cert SHA-256, base64url as Google returns it>'];
const MAX_AGE_MS = 5 * 60 * 1000;
const seenNonces = new Map(); // use Redis or your DB in production

const auth = new google.auth.GoogleAuth({
  keyFile: process.env.GOOGLE_APPLICATION_CREDENTIALS,   // service-account JSON
  scopes: ['https://www.googleapis.com/auth/playintegrity'],
});
const playintegrity = google.playintegrity({ version: 'v1', auth });

const app = express();
app.use(express.json({ limit: '16kb' }));

app.post('/v1/device-integrity/verify', async (req, res) => {
  const reject = () => res.json({ decision: 'REJECT' });
  const { integrity_token: token, request_payload: payload } = req.body || {};
  if (typeof token !== 'string' || !/^[0-9a-f]{32}:\d{13}$/.test(payload || '')) return reject();

  const nonce = payload.split(':')[0];
  const now = Date.now();
  if (seenNonces.has(nonce)) return reject();            // replay
  seenNonces.set(nonce, now);                            // expire entries after MAX_AGE_MS

  let verdict;
  try {
    const { data } = await playintegrity.v1.decodeIntegrityToken({
      packageName: PACKAGE_NAME,
      requestBody: { integrity_token: token },
    });
    verdict = data.tokenPayloadExternal;
  } catch (e) {
    return res.status(503).json({ error: 'decode_failed' }); // app falls back to local checks
  }

  const rd = verdict.requestDetails || {};
  const ai = verdict.appIntegrity || {};
  const di = verdict.deviceIntegrity || {};
  const expectedHash = crypto.createHash('sha256').update(payload, 'utf8').digest('hex');

  const ok =
    rd.requestPackageName === PACKAGE_NAME &&
    rd.requestHash === expectedHash &&
    Math.abs(now - Number(rd.timestampMillis)) <= MAX_AGE_MS &&
    ai.appRecognitionVerdict === 'PLAY_RECOGNIZED' &&
    (ai.certificateSha256Digest || []).some((d) => CERT_SHA256.includes(d)) &&
    (di.deviceRecognitionVerdict || []).includes('MEETS_DEVICE_INTEGRITY');

  res.json({ decision: ok ? 'ALLOW' : 'REJECT' });
});

app.listen(process.env.PORT || 8080);
```

**Backend checklist**

- [ ] HTTPS only, with a valid certificate.
- [ ] Service-account key kept in a secret manager, never in the app or the repo.
- [ ] Nonce replay store shared by all instances (Redis or a database), with expiry.
- [ ] Rate limiting on the endpoint. The SDK sends no user credentials; add your own app session or auth header checks in front of it if your norms require them.
- [ ] Monitor your Play Integrity quota (Play Console → *App integrity*); the default daily limit can be raised on request.
- [ ] Decide your policy for each verdict field and for "Google unavailable" (fail-open via 5xx, or fail-closed via `REJECT`).

---

## 11. API summary

| Method | Platform | Returns | Needs an active license |
|--------|----------|---------|:-----------------------:|
| `RootedDetector.initialize(licenseId:, licenseKey:)` | Both | `Future<LicenseResult>` | — |
| `RootedDetector.license` | Both | `LicenseResult?` (last result) | — |
| `RootedDetector.isDeviceRooted()` | Android | `Future<bool>` | Yes |
| `RootedDetector.getRootCheckReport()` | Android | `Future<RootCheckReport>` | Yes |
| `RootedDetector.isDeviceJailbroken()` | iOS | `Future<bool>` | Yes |
| `RootedDetector.getJailbreakCheckReport()` | iOS | `Future<JailbreakCheckReport>` | Yes |
| `RootedDetector.isDeviceCompromised(backendUrl:, projectNumber:)` | Both (Play Integrity on Android only) | `Future<bool>` | Yes |
| `RootedDetector.enableFlutterErrorReporting()` | Both | `void` | No (uploads need one) |
| `RootedDetector.recordError(error, stackTrace, fatal:)` | Both | `Future<void>` | No (uploads need one) |

---

## 12. Troubleshooting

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

## 13. Requirements

- Flutter `>= 3.10`, Dart `>= 3.0`
- Android `minSdk 21`
- iOS `12.0+`
- Network access when the license is activated (each app launch)

---

## 14. For maintainers: updating the native SDKs

*This section is for FlyersSoft developers; apps using the plugin don't need it.*

This plugin contains no detection logic. It bundles two prebuilt binaries,
built from private repos:

| Platform | Built in | Bundled here at | Wired up by |
|---|---|---|---|
| Android | `rooted_detector_android` → `rooted-detector-android-<version>.aar` | `android/m2repository/com/flyerssoft/rooted-detector-android/` (a local Maven repo) | `android/build.gradle`: `implementation 'com.flyerssoft:rooted-detector-android:<version>'` |
| iOS | `rooted_detector_ios` → `RootedDetector.xcframework` | `ios/rooted_detector/Frameworks/RootedDetector.xcframework` | `ios/rooted_detector/Package.swift` (Swift Package Manager `binaryTarget`) and `ios/rooted_detector.podspec` (CocoaPods `vendored_frameworks`) |

Always give a new binary a **higher version** than the bundled one, and keep
Android, iOS and the plugin versions in step.

### Android: build and bundle the AAR

1. **Build** in `rooted_detector_android` (needs JDK 17 and the Android SDK):

   ```bash
   rm -rf dist   # start clean, so no older build is copied by mistake
   ./gradlew :rooteddetector:testDebugUnitTest :rooteddetector:publishReleasePublicationToDistRepository -PsdkVersion=0.2.0
   ```

   Output: `dist/com/flyerssoft/rooted-detector-android/0.2.0/rooted-detector-android-0.2.0.aar`
   (plus `.pom`, `.module`, `maven-metadata.xml` and checksums). Keep the R8
   `rooteddetector/build/outputs/mapping/release/mapping.txt` privately for
   that version.

2. **Bundle** it here (adjust the path to the Android repo):

   ```bash
   rm -rf android/m2repository/com/flyerssoft/rooted-detector-android
   cp -R ../rooted_detector_android/dist/com/flyerssoft/rooted-detector-android android/m2repository/com/flyerssoft/
   ```

3. **Bump** the version in `android/build.gradle`:

   ```groovy
   implementation 'com.flyerssoft:rooted-detector-android:0.2.0'
   ```

4. If the SDK's public API changed, update the bridge
   `android/src/main/kotlin/com/flyerssoft/rooted_detector/RootedDetectorPlugin.kt`
   (and `lib/rooted_detector.dart`).

Full details: section 2 of the `rooted_detector_android` README.

### iOS: build and bundle the XCFramework

1. **Set the version** in `rooted_detector_ios/VERSION` (for example `0.2.0`).

2. **Build**, either:
   - **on a Mac** (Xcode required), in `rooted_detector_ios`:

     ```bash
     ./build_xcframework.sh
     ```

     Output: `build/RootedDetector.xcframework` (plus a `.zip` and `.sha256`).

   - **or on GitHub Actions** (no Mac needed): push to the iOS repo's branch;
     its *Build XCFramework* workflow tests and builds it and publishes a
     pre-release `ci-<branch>-<version>-<sha>`. Download and unzip it:

     ```bash
     gh release download ci-<branch>-0.2.0-<sha> --repo FlyersSoft-Mobile/rooted_detector_ios --dir build
     cd build && unzip -q RootedDetector.xcframework.zip && cd ..
     ```

3. **Bundle** it here (adjust the path to the iOS repo):

   ```bash
   rm -rf ios/rooted_detector/Frameworks/RootedDetector.xcframework
   cp -R ../rooted_detector_ios/build/RootedDetector.xcframework ios/rooted_detector/Frameworks/
   ```

   No other change is needed: `Package.swift` and the podspec both point at
   this folder.

4. If the SDK's public API changed, update the bridge
   `ios/rooted_detector/Sources/rooted_detector/RootedDetectorPlugin.swift`
   (and `lib/rooted_detector.dart`).

Full details: section 2 of the `rooted_detector_ios` README.

### Release the plugin

1. Bump `version` in `pubspec.yaml` and add a `CHANGELOG.md` entry naming the
   bundled Android and iOS versions.
2. Check locally:

   ```bash
   flutter analyze && flutter test
   ```

3. Commit and push:

   ```bash
   git add android ios lib pubspec.yaml CHANGELOG.md && git commit -m "Bundle native SDKs Android 0.2.0 / iOS 0.2.0" && git push
   ```

   The plugin's CI (`.github/workflows/ios-build.yml`) analyzes and tests the
   plugin, then builds a test app for iOS with both Swift Package Manager and
   CocoaPods. Wait for it to pass before merging into the release branch.

### Pick it up in an app

In an app that depends on the plugin through a Git ref (for example
`device_security_checker`):

```bash
flutter pub upgrade rooted_detector   # moves pubspec.lock to the new plugin commit
flutter clean && flutter pub get
```

Stop the app and run it again (a hot reload does not pick up native changes).
Check that `pubspec.lock` → `rooted_detector` → `resolved-ref` is the plugin
commit you pushed.
