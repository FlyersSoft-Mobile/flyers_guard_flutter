import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flyers_guard/flyers_guard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flyers_guard');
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
          'clientName': 'Lifetime Client',
          'clientId': 'CLIENT-LIFETIME',
          'expiresAt': null,
        });

    final license = await FlyersGuard.initialize(
      packageId: 'PKG-FLYERS-DSC',
      clientId: 'CLIENT-LIFETIME',
      licenseKey: 'key',
    );

    expect(calls.single.method, 'initialize');
    expect(calls.single.arguments, {
      'packageId': 'PKG-FLYERS-DSC',
      'clientId': 'CLIENT-LIFETIME',
      'licenseKey': 'key',
    });
    expect(license.isValid, isTrue);
    expect(license.clientName, 'Lifetime Client');
    expect(license.clientId, 'CLIENT-LIFETIME');
    expect(license.expiresAt, isNull);
    expect(FlyersGuard.license, same(license));
  });

  test('initialize maps a rejected license and its expiry', () async {
    mockNative((call) async => {'isValid': false, 'reason': 'expired', 'expiresAt': '2026-01-01T00:00:00Z'});

    final license = await FlyersGuard.initialize(packageId: 'P', clientId: 'C', licenseKey: 'K');

    expect(license.isValid, isFalse);
    expect(license.reason, 'expired');
    expect(license.expiresAt, DateTime.utc(2026));
  });

  test('native LICENSE_INVALID becomes FlyersGuardLicenseException', () async {
    mockNative((call) async =>
        throw PlatformException(code: 'LICENSE_INVALID', message: 'not_initialized'));

    await expectLater(
      FlyersGuard.getRootCheckReport(),
      throwsA(isA<FlyersGuardLicenseException>()
          .having((e) => e.reason, 'reason', 'not_initialized')),
    );
    await expectLater(FlyersGuard.getJailbreakCheckReport(), throwsA(isA<FlyersGuardLicenseException>()));
    await expectLater(FlyersGuard.isDeviceCompromised(), throwsA(isA<FlyersGuardLicenseException>()));
  });

  test('other platform errors are rethrown unchanged', () async {
    mockNative((call) async => throw PlatformException(code: 'INTERNAL'));

    await expectLater(
      FlyersGuard.getRootCheckReport(),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'INTERNAL')),
    );
  });
}
