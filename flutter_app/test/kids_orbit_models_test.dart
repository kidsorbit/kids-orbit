import 'package:flutter_test/flutter_test.dart';
import 'package:kids_orbit/services/kids_orbit_api.dart';
import 'package:kids_orbit/permission_setup.dart';

void main() {
  group('Permission setup completion rule', () {
    test('requires every runtime permission and Notification Access', () {
      expect(arePermissionsComplete([true, true, true], true), isTrue);
      expect(arePermissionsComplete([true, false, true], true), isFalse);
      expect(arePermissionsComplete([true, true, true], false), isFalse);
    });

    test('never requests permissions that Android already granted', () {
      final requested = permissionsNeedingRequest<String>(
        ['camera', 'microphone', 'location'],
        (permission) => permission == 'camera' || permission == 'microphone',
      );
      expect(requested, ['camera', 'microphone']);
    });

    test('requests nothing when every permission is already granted', () {
      final requested = permissionsNeedingRequest<int>(
        [1, 2, 3],
        (_) => true,
      );
      expect(requested, isEmpty);
    });
  });

  group('Pending pairing expiry', () {
    test('returns remaining seconds and expires old codes', () {
      expect(
        pendingPairingSeconds(expiresAtEpochMs: 12000, nowEpochMs: 2000),
        10,
      );
      expect(
        pendingPairingSeconds(expiresAtEpochMs: 1999, nowEpochMs: 2000),
        0,
      );
      expect(
        pendingPairingSeconds(expiresAtEpochMs: 900000, nowEpochMs: 0),
        600,
      );
    });
  });

  group('ChildPairingCode', () {
    test('keeps the one-time code and expiry supplied by the server', () {
      const code = ChildPairingCode(code: '482913', expiresInSeconds: 600);
      expect(code.code, '482913');
      expect(code.expiresInSeconds, 600);
    });
  });

  group('ParentDevice.fromJson', () {
    test('parses a linked device returned by the API', () {
      final device = ParentDevice.fromJson({
        'deviceId': 'child-123',
        'deviceLabel': 'Child phone',
        'pairedAt': '2026-12-08T12:00:00Z',
      });

      expect(device.deviceId, 'child-123');
      expect(device.deviceLabel, 'Child phone');
      expect(device.pairedAt, '2026-12-08T12:00:00Z');
    });

    test('uses a safe label when the API omits the device label', () {
      final device = ParentDevice.fromJson({'deviceId': 'child-456'});

      expect(device.deviceId, 'child-456');
      expect(device.deviceLabel, 'Child device');
      expect(device.pairedAt, isNull);
    });
  });

  group('ParentActivityEvent', () {
    test('parses timestamped event and payload from parent history API', () {
      final event = ParentActivityEvent.fromJson({
        'type': 'DEVICE_STATUS',
        'ts': 1796745600000,
        'payload': {'batteryPercent': 82, 'charging': true},
        'receivedAt': 1796745601000,
      });

      expect(event.type, 'DEVICE_STATUS');
      expect(event.timestampMs, 1796745600000);
      expect(event.payload['batteryPercent'], 82);
      expect(event.receivedAtMs, 1796745601000);
    });

    test('handles incomplete event data safely', () {
      final event = ParentActivityEvent.fromJson({'type': 'LOCATION'});
      expect(event.type, 'LOCATION');
      expect(event.timestampMs, 0);
      expect(event.payload, isEmpty);
      expect(event.receivedAtMs, 0);
    });

    test('parses metadata-only notification activity without content fields', () {
      final event = ParentActivityEvent.fromJson({
        'type': 'NOTIFICATION',
        'ts': 1796745600000,
        'payload': {
          'packageName': 'com.example.chat',
          'sharingMode': 'opt_in_metadata_only',
        },
        'receivedAt': 1796745601000,
      });

      expect(event.type, 'NOTIFICATION');
      expect(event.payload['packageName'], 'com.example.chat');
      expect(event.payload['sharingMode'], 'opt_in_metadata_only');
      expect(event.payload.containsKey('text'), isFalse);
      expect(event.payload.containsKey('message'), isFalse);
    });

    test('parses privacy-minimal app usage summary entries', () {
      final event = ParentActivityEvent.fromJson({
        'type': 'APP_USAGE',
        'ts': 1796745600000,
        'payload': {
          'periodHours': 24,
          'appCount': 1,
          'sharingMode': 'one_time_user_initiated',
          'apps': [
            {
              'packageName': 'com.example.reader',
              'foregroundMs': 3600000,
              'lastUsedAt': 1796745500000,
            },
          ],
        },
        'receivedAt': 1796745601000,
      });

      expect(event.type, 'APP_USAGE');
      expect(event.payload['periodHours'], 24);
      final apps = event.payload['apps'] as List;
      expect(apps.single['packageName'], 'com.example.reader');
      expect(apps.single['foregroundMs'], 3600000);
    });
  });

  group('KidsOrbitHealth', () {
    test('reports all services online only when both checks pass', () {
      expect(
        const KidsOrbitHealth(gatewayOnline: true, streamOnline: true).allOnline,
        isTrue,
      );
      expect(
        const KidsOrbitHealth(gatewayOnline: true, streamOnline: false).allOnline,
        isFalse,
      );
      expect(
        const KidsOrbitHealth(gatewayOnline: false, streamOnline: true).allOnline,
        isFalse,
      );
    });
  });
}
