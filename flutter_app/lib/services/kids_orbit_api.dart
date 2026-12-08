import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

const kidsOrbitApiBase = 'https://kidsorbitapp.duckdns.org';

int pendingPairingSeconds({required int expiresAtEpochMs, required int nowEpochMs}) =>
    ((expiresAtEpochMs - nowEpochMs) / 1000).ceil().clamp(0, 600).toInt();

class KidsOrbitPairingResult {
  final String deviceId;
  const KidsOrbitPairingResult(this.deviceId);
}

class KidsOrbitPairing {
  static const _storage = FlutterSecureStorage();
  static const _deviceIdKey = 'kids_orbit_device_id';
  static const _deviceTokenKey = 'kids_orbit_device_token';
  static const _pendingCodeKey = 'kids_orbit_pending_pairing_code';
  static const _pendingExpiryKey = 'kids_orbit_pending_pairing_expiry';
  static const _permissionSetupCompleteKey = 'kids_orbit_permission_setup_complete';

  static Future<String> _deviceId() async {
    var deviceId = await _storage.read(key: _deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = const Uuid().v4();
      await _storage.write(key: _deviceIdKey, value: deviceId);
    }
    return deviceId;
  }

  static Future<Map> _postJson(String path, Map<String, dynamic> payload) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final body = jsonEncode(payload);
      request.contentLength = utf8.encode(body).length;
      request.write(body);
      final response = await request.close().timeout(const Duration(seconds: 15));
      final raw = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const HttpException('Unexpected server response.');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(decoded['error']?.toString() ?? 'Pairing request failed.');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  static Future<ChildPairingCode> createCode({
    required String deviceLabel,
  }) async {
    final deviceId = await _deviceId();
    final result = await _postJson('/v1/devices/pairing-codes', {
      'deviceId': deviceId,
      'deviceLabel': deviceLabel.trim().isEmpty ? 'Child device' : deviceLabel.trim(),
    });
    final code = result['code'];
    if (code is! String || code.length != 6) {
      throw const HttpException('The server returned an invalid pairing code.');
    }
    return ChildPairingCode(code: code, expiresInSeconds: (result['expiresInSeconds'] as num?)?.toInt() ?? 600);
  }

  /// Returns true only after the parent claims this phone's code.
  static Future<bool> checkPairingStatus(String code) async {
    final deviceId = await _deviceId();
    final result = await _postJson('/v1/devices/pairing-status', {
      'pairingCode': code,
      'deviceId': deviceId,
    });
    if (result['status'] != 'paired') return false;
    final token = result['deviceToken'];
    if (token is! String || token.isEmpty) {
      throw const HttpException('The server did not return a device token.');
    }
    await _storage.write(key: _deviceTokenKey, value: token);
    await clearPendingCode();
    return true;
  }

  static Future<void> savePendingCode(ChildPairingCode pairingCode) async {
    final expiresAt = DateTime.now().toUtc().millisecondsSinceEpoch +
        pairingCode.expiresInSeconds * 1000;
    await _storage.write(key: _pendingCodeKey, value: pairingCode.code);
    await _storage.write(key: _pendingExpiryKey, value: expiresAt.toString());
  }

  static Future<ChildPairingCode?> loadPendingCode() async {
    final code = await _storage.read(key: _pendingCodeKey);
    final expiryText = await _storage.read(key: _pendingExpiryKey);
    final expiry = int.tryParse(expiryText ?? '');
    if (code == null || code.isEmpty || expiry == null) {
      await clearPendingCode();
      return null;
    }
    final remaining = pendingPairingSeconds(
      expiresAtEpochMs: expiry,
      nowEpochMs: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (remaining <= 0) {
      await clearPendingCode();
      return null;
    }
    return ChildPairingCode(code: code, expiresInSeconds: remaining);
  }

  static Future<void> clearPendingCode() async {
    await _storage.delete(key: _pendingCodeKey);
    await _storage.delete(key: _pendingExpiryKey);
  }

  static Future<Map> _deviceRequest(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final token = await _storage.read(key: _deviceTokenKey);
    if (token == null || token.isEmpty) {
      throw const HttpException('This child device is not paired.');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.openUrl(method, Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set('X-Device-Token', token);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        final payload = jsonEncode(body);
        request.contentLength = utf8.encode(payload).length;
        request.write(payload);
      }
      final response = await request.close().timeout(const Duration(seconds: 25));
      final raw = await response.transform(utf8.decoder).join();
      final decoded = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw);
      if (decoded is! Map) throw const HttpException('Unexpected device response.');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(decoded['error']?.toString() ?? 'Device request failed.');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  /// Reports a foreground heartbeat for the paired child device. This is
  /// sent only while Kids Orbit is visibly open; stale timestamps let the
  /// parent distinguish an old connection from a currently active one.
  static Future<void> reportHeartbeat() async {
    await _deviceRequest('/v1/devices/heartbeat',
      method: 'POST',
      body: {
        'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
        'appState': 'foreground',
        'cameraActive': false,
        'microphoneActive': false,
        'screenCaptureActive': false,
      },
    );
  }

  /// Sends a single location fix only after an explicit user action.
  static Future<void> reportLocation({
    required double latitude,
    required double longitude,
    required double accuracyMeters,
  }) async {
    if (!latitude.isFinite || !longitude.isFinite ||
        latitude < -90 || latitude > 90 ||
        longitude < -180 || longitude > 180 ||
        !accuracyMeters.isFinite || accuracyMeters < 0) {
      throw ArgumentError('Invalid location coordinates or accuracy.');
    }
    final deviceId = await _deviceId();
    await _deviceRequest('/v1/devices/events',
      method: 'POST',
      body: {
        'deviceId': deviceId,
        'events': [
          {
            'type': 'LOCATION',
            'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
            'payload': {
              'latitude': latitude,
              'longitude': longitude,
              'accuracyMeters': accuracyMeters,
              'sharingMode': 'one_time_user_initiated',
            },
          },
        ],
      },
    );
  }

  /// Sends notification app identifiers and timestamps only after child opt-in.
  /// Notification titles, bodies, message text, OTPs and images are never collected.
  static Future<void> reportNotificationMetadata(List<Map<String, dynamic>> items) async {
    if (items.length > 50) {
      throw ArgumentError('At most 50 notification metadata entries may be sent at once.');
    }
    final events = <Map<String, dynamic>>[];
    for (final item in items) {
      final packageName = item['packageName'];
      final postedAt = item['postedAt'];
      if (packageName is! String || packageName.isEmpty || packageName.length > 255 ||
          postedAt is! int || postedAt < 0) {
        throw ArgumentError('Invalid notification metadata entry.');
      }
      events.add({
        'type': 'NOTIFICATION',
        'ts': postedAt,
        'payload': {
          'packageName': packageName,
          'sharingMode': 'opt_in_metadata_only',
        },
      });
    }
    if (events.isEmpty) return;
    final deviceId = await _deviceId();
    await _deviceRequest('/v1/devices/events',
      method: 'POST',
      body: {'deviceId': deviceId, 'events': events},
    );
  }

  /// Reports a user-approved, one-time 24-hour foreground usage summary.
  /// Only package identifiers and aggregate durations are sent; no app content.
  static Future<void> reportAppUsageSummary(List<Map<String, dynamic>> apps) async {
    if (apps.length > 20) {
      throw ArgumentError('Usage summary may contain at most 20 apps.');
    }
    final sanitized = <Map<String, dynamic>>[];
    for (final app in apps) {
      final packageName = app['packageName'];
      final foregroundMs = app['foregroundMs'];
      final lastUsedAt = app['lastUsedAt'];
      if (packageName is! String || packageName.isEmpty || packageName.length > 255 ||
          foregroundMs is! int || foregroundMs < 0 ||
          lastUsedAt is! int || lastUsedAt < 0) {
        throw ArgumentError('Invalid app usage summary entry.');
      }
      if (foregroundMs == 0) continue;
      sanitized.add({
        'packageName': packageName,
        'foregroundMs': foregroundMs,
        'lastUsedAt': lastUsedAt,
      });
    }
    final deviceId = await _deviceId();
    await _deviceRequest('/v1/devices/events',
      method: 'POST',
      body: {
        'deviceId': deviceId,
        'events': [
          {
            'type': 'APP_USAGE',
            'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
            'payload': {
              'periodHours': 24,
              'appCount': sanitized.length,
              'apps': sanitized,
              'sharingMode': 'one_time_user_initiated',
            },
          },
        ],
      },
    );
  }

  /// Adds a minimal app-state event to the child's activity timeline.
  /// Only the app visibility state is sent; no private content is collected.
  static Future<void> reportAppState(String appState) async {
    if (appState != 'foreground' && appState != 'background') {
      throw ArgumentError.value(appState, 'appState', 'Unsupported app state.');
    }
    final deviceId = await _deviceId();
    await _deviceRequest('/v1/devices/events',
      method: 'POST',
      body: {
        'deviceId': deviceId,
        'events': [
          {
            'type': 'DEVICE_STATUS',
            'ts': DateTime.now().toUtc().millisecondsSinceEpoch,
            'payload': {'appState': appState},
          },
        ],
      },
    );
  }

  /// Long-polls the authenticated device command queue. This only receives
  /// commands; platform handlers must still enforce Android user approval.
  static Future<List<Map<String, dynamic>>> pollCommands({int waitSeconds = 15}) async {
    final wait = waitSeconds.clamp(0, 20);
    final result = await _deviceRequest('/v1/devices/commands?wait=$wait');
    final commands = result['commands'];
    if (commands is! List) return const [];
    return commands.whereType<Map>().map((item) =>
      Map<String, dynamic>.from(item)).toList(growable: false);
  }

  static Future<void> reportCommandResult({
    required String commandId,
    required bool success,
    String? detail,
  }) async {
    await _deviceRequest('/v1/devices/commands/result',
      method: 'POST',
      body: {
        'commandId': commandId,
        'status': success ? 'done' : 'failed',
        if (detail != null) 'detail': {'message': detail},
      },
    );
  }

  static Future<bool> isPaired() async =>
      (await _storage.read(key: _deviceTokenKey))?.isNotEmpty == true;

  static Future<bool> isPermissionSetupComplete() async =>
      (await _storage.read(key: _permissionSetupCompleteKey)) == 'true';

  static Future<void> markPermissionSetupComplete() async =>
      _storage.write(key: _permissionSetupCompleteKey, value: 'true');

  static Future<void> clearPermissionSetupComplete() async =>
      _storage.delete(key: _permissionSetupCompleteKey);
}

class ChildPairingCode {
  final String code;
  final int expiresInSeconds;
  const ChildPairingCode({required this.code, required this.expiresInSeconds});
}

class ParentDevice {
  final String deviceId;
  final String deviceLabel;
  final String? pairedAt;
  const ParentDevice({
    required this.deviceId,
    required this.deviceLabel,
    this.pairedAt,
  });

  factory ParentDevice.fromJson(Map data) => ParentDevice(
        deviceId: (data['deviceId'] ?? '').toString(),
        deviceLabel: (data['deviceLabel'] ?? 'Child device').toString(),
        pairedAt: data['pairedAt']?.toString(),
      );
}

class ParentActivityEvent {
  final String type;
  final int timestampMs;
  final Map<String, dynamic> payload;
  final int receivedAtMs;

  const ParentActivityEvent({
    required this.type,
    required this.timestampMs,
    required this.payload,
    required this.receivedAtMs,
  });

  factory ParentActivityEvent.fromJson(Map data) => ParentActivityEvent(
        type: (data['type'] ?? 'UNKNOWN').toString(),
        timestampMs: (data['ts'] as num?)?.toInt() ?? 0,
        payload: data['payload'] is Map
            ? Map<String, dynamic>.from(data['payload'] as Map)
            : const <String, dynamic>{},
        receivedAtMs: (data['receivedAt'] as num?)?.toInt() ?? 0,
      );

  DateTime get occurredAt =>
      DateTime.fromMillisecondsSinceEpoch(timestampMs).toLocal();
}

class KidsOrbitHealth {
  final bool gatewayOnline;
  final bool streamOnline;
  final String? error;

  const KidsOrbitHealth({
    required this.gatewayOnline,
    required this.streamOnline,
    this.error,
  });

  bool get allOnline => gatewayOnline && streamOnline;
}

class KidsOrbitApi {
  static Future<bool> _check(String path) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(
        Uri.parse('$kidsOrbitApiBase$path'),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
            const Duration(seconds: 10),
          );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) return false;
      final decoded = jsonDecode(body);
      return decoded is Map && decoded['ok'] == true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<KidsOrbitHealth> checkHealth() async {
    final results = await Future.wait([
      _check('/health'),
      _check('/healthz'),
    ]);
    return KidsOrbitHealth(
      gatewayOnline: results[0],
      streamOnline: results[1],
      error: results.every((value) => value)
          ? null
          : 'One or more services could not be reached.',
    );
  }

  static const _parentStorage = FlutterSecureStorage();
  static const _parentSessionKey = 'kids_orbit_parent_session';

  static Future<Map> _parentRequest(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.openUrl(method, Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.contentType = ContentType.json;
      if (authenticated) {
        final token = await _parentStorage.read(key: _parentSessionKey);
        if (token == null || token.isEmpty) {
          throw const HttpException('Please sign in to your parent account.');
        }
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        final payload = jsonEncode(body);
        request.contentLength = utf8.encode(payload).length;
        request.write(payload);
      }
      final response = await request.close().timeout(const Duration(seconds: 15));
      final raw = await response.transform(utf8.decoder).join();
      final decoded = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw);
      if (decoded is! Map) throw const HttpException('Unexpected server response.');
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded['error']?.toString() ?? 'Request failed.';
        throw HttpException(message);
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> parentRegister({
    required String email,
    required String password,
  }) async {
    await _parentRequest(
      '/v1/parent/register',
      method: 'POST',
      authenticated: false,
      body: {'email': email.trim(), 'password': password},
    );
  }

  static Future<void> parentSignIn({
    required String email,
    required String password,
  }) async {
    final result = await _parentRequest(
      '/v1/parent/login',
      method: 'POST',
      authenticated: false,
      body: {'email': email.trim(), 'password': password},
    );
    final token = result['sessionToken'];
    if (token is! String || token.isEmpty) {
      throw const HttpException('The server did not return a parent session.');
    }
    await _parentStorage.write(key: _parentSessionKey, value: token);
  }

  static Future<void> parentSignOut() =>
      _parentStorage.delete(key: _parentSessionKey);

  static Future<bool> hasParentSession() async =>
      (await _parentStorage.read(key: _parentSessionKey))?.isNotEmpty == true;

  static Future<ParentDevice> claimChildPairingCode({
    required String code,
  }) async {
    final result = await _parentRequest(
      '/v1/parent/pair-device',
      method: 'POST',
      body: {'pairingCode': code.trim()},
    );
    final device = result['device'];
    if (device is! Map) {
      throw const HttpException('The server did not return the linked device.');
    }
    return ParentDevice.fromJson(device);
  }

  static Future<List<ParentDevice>> getParentDevices() async {
    final result = await _parentRequest('/v1/parent/devices');
    final items = result['devices'];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map(ParentDevice.fromJson)
        .toList(growable: false);
  }

  /// Loads bounded event history for a device owned by the signed-in parent.
  static Future<Map<String, dynamic>> getParentActivity({
    required String deviceId,
    int limit = 50,
    int? beforeTs,
  }) async {
    if (deviceId.trim().isEmpty) {
      throw const HttpException('A child device must be selected.');
    }
    final query = StringBuffer(
      '/v1/parent/events?deviceId=${Uri.encodeQueryComponent(deviceId)}&limit=${limit.clamp(1, 100)}',
    );
    if (beforeTs != null) query.write('&beforeTs=$beforeTs');
    final path = query.toString();
    final result = await _parentRequest(path);
    final rawEvents = result['events'];
    final events = rawEvents is List
        ? rawEvents.whereType<Map>().map(ParentActivityEvent.fromJson).toList()
        : <ParentActivityEvent>[];
    return {
      'events': events,
      'heartbeat': result['heartbeat'] is Map
          ? Map<String, dynamic>.from(result['heartbeat'] as Map)
          : null,
    };
  }

  /// Queues a supported action for a device owned by the signed-in parent.
  /// The gateway must expose POST /v1/parent/commands and verify ownership.
  static Future<String> sendCommand({
    required String deviceId,
    required String kind,
    Map<String, dynamic>? args,
  }) async {
    // The gateway owns the canonical COMMAND_KINDS allowlist. Keep the
    // client permissive here so its list cannot drift from server policy.
    if (deviceId.trim().isEmpty || kind.trim().isEmpty) {
      throw const HttpException('A device and command kind are required.');
    }
    final result = await _parentRequest(
      '/v1/parent/commands',
      method: 'POST',
      body: {
        'deviceId': deviceId,
        'kind': kind,
        if (args != null) 'args': args,
      },
    );
    final id = result['id'];
    if (id is! String || id.isEmpty) {
      throw const HttpException('The server did not confirm the command.');
    }
    return id;
  }


}

class BackendStatusCard extends StatefulWidget {
  const BackendStatusCard({super.key});

  @override
  State<BackendStatusCard> createState() => _BackendStatusCardState();
}

class _BackendStatusCardState extends State<BackendStatusCard> {
  KidsOrbitHealth? health;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (mounted) setState(() => loading = true);
    final result = await KidsOrbitApi.checkHealth();
    if (!mounted) return;
    setState(() {
      health = result;
      loading = false;
    });
  }

  Widget _service(String name, bool? online) {
    final color = online == null
        ? Colors.white38
        : online
            ? const Color(0xFF36D6B0)
            : const Color(0xFFFF8B8B);
    final label = online == null ? 'CHECKING' : online ? 'ONLINE' : 'OFFLINE';
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(name,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ),
        Text(label,
            style: TextStyle(
                color: color,
                fontSize: 9,
                letterSpacing: 1,
                fontWeight: FontWeight.bold)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = health;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12243D),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_done_rounded,
                  color: Color(0xFF8EAEFF), size: 20),
              const SizedBox(width: 9),
              const Expanded(
                child: Text('Kids Orbit server',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              IconButton(
                tooltip: 'Refresh server status',
                onPressed: loading ? null : refresh,
                icon: const Icon(Icons.refresh_rounded, size: 19),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _service('Gateway API', current?.gatewayOnline),
          const SizedBox(height: 10),
          _service('Live Stream Relay', current?.streamOnline),
          if (current != null && !current.allOnline) ...[
            const SizedBox(height: 10),
            const Text('Connection check failed. Please try again.',
                style: TextStyle(color: Colors.white54, fontSize: 10)),
          ],
          const SizedBox(height: 8),
          const Text('Secure HTTPS connection',
              style: TextStyle(color: Colors.white38, fontSize: 10)),
        ],
      ),
    );
  }
}
