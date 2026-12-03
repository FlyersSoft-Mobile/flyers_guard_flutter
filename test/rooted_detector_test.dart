import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rooted_detector/rooted_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('rooted_detector');
  final calls = <MethodCall>[];

  void mockNative(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);

  test('initialize forwards the credentials and maps a valid license', () async {
    mockNative((call) async => {
          'isValid': true,
          'reason': null,
          'licenseId': '1dd2663b-d744-483f-9751-c3b66dab6fa6',
          'clientName': 'Flyers Soft (Demo)',
          'clientCode': 'FLYERS-DEMO',
          'projectCode': 'DEMO-LIFETIME',
          'projectName': 'Demo - Lifetime',
          'licenseType': 'lifetime',
          'expiresAt': null,
        });

    final license = await RootedDetector.initialize(
      licenseId: '1dd2663b-d744-483f-9751-c3b66dab6fa6',
      licenseKey: 'key',
    );

    expect(calls.single.method, 'initialize');
    expect(calls.single.arguments, {
      'licenseId': '1dd2663b-d744-483f-9751-c3b66dab6fa6',
      'licenseKey': 'key',
    });
    expect(license.isValid, isTrue);
    expect(license.licenseId, '1dd2663b-d744-483f-9751-c3b66dab6fa6');
    expect(license.clientName, 'Flyers Soft (Demo)');
    expect(license.clientCode, 'FLYERS-DEMO');
    expect(license.projectCode, 'DEMO-LIFETIME');
    expect(license.projectName, 'Demo - Lifetime');
    expect(license.licenseType, 'lifetime');
    expect(license.expiresAt, isNull);
    expect(RootedDetector.license, same(license));
  });

  test('initialize maps a rejected license and its expiry', () async {
    mockNative((call) async => {'isValid': false, 'reason': 'expired', 'expiresAt': '2026-01-01T00:00:00Z'});

    final license = await RootedDetector.initialize(licenseId: 'L', licenseKey: 'K');

    expect(license.isValid, isFalse);
    expect(license.reason, 'expired');
    expect(license.expiresAt, DateTime.utc(2026));
  });

  test('native LICENSE_INVALID becomes RootedDetectorLicenseException', () async {
    mockNative((call) async =>
        throw PlatformException(code: 'LICENSE_INVALID', message: 'not_initialized'));

    await expectLater(
      RootedDetector.getRootCheckReport(),
      throwsA(isA<RootedDetectorLicenseException>()
          .having((e) => e.reason, 'reason', 'not_initialized')),
    );
    await expectLater(RootedDetector.getJailbreakCheckReport(), throwsA(isA<RootedDetectorLicenseException>()));
    await expectLater(RootedDetector.isDeviceCompromised(), throwsA(isA<RootedDetectorLicenseException>()));
  });

  test('other platform errors are rethrown unchanged', () async {
    mockNative((call) async => throw PlatformException(code: 'INTERNAL'));

    await expectLater(
      RootedDetector.getRootCheckReport(),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'INTERNAL')),
    );
  });

  test('recordError forwards the error to the native crash log', () async {
    mockNative((call) async => null);

    await RootedDetector.recordError(StateError('boom'), StackTrace.fromString('#0 main'), fatal: true);

    expect(calls.single.method, 'recordError');
    expect(calls.single.arguments, {
      'type': 'StateError',
      'message': 'Bad state: boom',
      'stackTrace': '#0 main',
      'fatal': true,
      'source': 'flutter',
    });
  });

  test('recordError never throws', () async {
    mockNative((call) async => throw PlatformException(code: 'INTERNAL'));
    await RootedDetector.recordError(Exception('x'), null);
    expect(calls.single.arguments['stackTrace'], isNull);
  });

  test('enableFlutterErrorReporting reports and chains Flutter errors', () async {
    mockNative((call) async => null);
    final original = FlutterError.onError;
    FlutterErrorDetails? chained;
    FlutterError.onError = (details) => chained = details;
    addTearDown(() => FlutterError.onError = original);

    RootedDetector.enableFlutterErrorReporting();
    final details = FlutterErrorDetails(exception: ArgumentError('bad'), stack: StackTrace.empty);
    FlutterError.onError!(details);
    await Future<void>.delayed(Duration.zero);

    expect(chained, same(details));
    expect(calls.single.method, 'recordError');
    expect((calls.single.arguments as Map)['type'], 'ArgumentError');
  });
}
