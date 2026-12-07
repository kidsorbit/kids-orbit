import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

const kidsOrbitApiBase = 'https://kidsorbitapp.duckdns.org';


class KidsOrbitPairingResult {
  final String deviceId;
  const KidsOrbitPairingResult(this.deviceId);
}

class KidsOrbitPairing {
  static const _storage = FlutterSecureStorage();
  static const _deviceIdKey = 'kids_orbit_device_id';
  static const _deviceTokenKey = 'kids_orbit_device_token';

  static Future<KidsOrbitPairingResult> pair({
    required String code,
    required String deviceLabel,
  }) async {
    if (code.length != 6 || code.codeUnits.any((unit) => unit < 48 || unit > 57)) {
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
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));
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
).hasMatch(code)) {
      throw const FormatException('Enter the 6-digit parent pairing code.');
    }

    var deviceId = await _storage.read(key: _deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = const Uuid().v4();
      await _storage.write(key: _deviceIdKey, value: deviceId);
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(
        Uri.parse('$kidsOrbitApiBase/v1/devices/pair'),
      );
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode({
        'pairingCode': code,
        'deviceId': deviceId,
        'deviceLabel': deviceLabel.trim().isEmpty ? 'Child device' : deviceLabel.trim(),
      }));
      final response = await request.close().timeout(const Duration(seconds: 15));
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (response.statusCode != HttpStatus.ok || decoded is! Map || decoded['deviceToken'] is! String) {
        final message = decoded is Map && decoded['error'] is String
            ? decoded['error'] as String
            : 'Pairing failed. Check the code and try again.';
        throw HttpException(message);
      }
      await _storage.write(key: _deviceTokenKey, value: decoded['deviceToken'] as String);
      return KidsOrbitPairingResult(deviceId);
    } finally {
      client.close(force: true);
    }
  }

  static Future<bool> isPaired() async =>
      (await _storage.read(key: _deviceTokenKey))?.isNotEmpty == true;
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
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));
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
).hasMatch(code)) {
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
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));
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
).hasMatch(code)) {
      throw const FormatException('Enter the 6-digit parent pairing code.');
    }

    var deviceId = await _storage.read(key: _deviceIdKey);
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = const Uuid().v4();
      await _storage.write(key: _deviceIdKey, value: deviceId);
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(
        Uri.parse('$kidsOrbitApiBase/v1/devices/pair'),
      );
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode({
        'pairingCode': code,
        'deviceId': deviceId,
        'deviceLabel': deviceLabel.trim().isEmpty ? 'Child device' : deviceLabel.trim(),
      }));
      final response = await request.close().timeout(const Duration(seconds: 15));
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (response.statusCode != HttpStatus.ok || decoded is! Map || decoded['deviceToken'] is! String) {
        final message = decoded is Map && decoded['error'] is String
            ? decoded['error'] as String
            : 'Pairing failed. Check the code and try again.';
        throw HttpException(message);
      }
      await _storage.write(key: _deviceTokenKey, value: decoded['deviceToken'] as String);
      return KidsOrbitPairingResult(deviceId);
    } finally {
      client.close(force: true);
    }
  }

  static Future<bool> isPaired() async =>
      (await _storage.read(key: _deviceTokenKey))?.isNotEmpty == true;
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
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse('$kidsOrbitApiBase$path'));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 10));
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
