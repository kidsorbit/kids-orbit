import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';

const _pageBackground = Color(0xFF041638);
const _panelBackground = Color(0xFF092653);
const _success = Color(0xFFFFD45A);
const _notificationAccessChannel = MethodChannel('kids_orbit/notification_access');

/// Shared completion rule used by the UI and unit tests.
bool arePermissionsComplete(
  Iterable<bool> permissionGranted,
  bool notificationAccessGranted,
) =>
    permissionGranted.every((granted) => granted) && notificationAccessGranted;

/// Filters out permissions already granted by Android, so granted permissions
/// are never included in another runtime permission request.
List<T> permissionsNeedingRequest<T>(
  Iterable<T> permissions,
  bool Function(T permission) isGranted,
) =>
    permissions.where((permission) => !isGranted(permission)).toList(growable: false);

class PermissionSetupPage extends StatefulWidget {
  final VoidCallback? onComplete;
  const PermissionSetupPage({super.key, this.onComplete});

  @override
  State<PermissionSetupPage> createState() => _PermissionSetupPageState();
}

class _PermissionSetupPageState extends State<PermissionSetupPage>
    with WidgetsBindingObserver {
  final List<_PermissionItem> _items = [
    _PermissionItem(
      title: 'Location',
      description: 'Allow location while using Kids Orbit. Background location is a separate Android permission and is not requested here.',
      permission: Permission.locationWhenInUse,
      icon: Icons.location_on_outlined,
    ),
    _PermissionItem(
      title: 'Camera',
      description: 'Allow camera access for a clearly shown, user-approved camera session.',
      permission: Permission.camera,
      icon: Icons.camera_alt_outlined,
    ),
    _PermissionItem(
      title: 'Microphone',
      description: 'Allow microphone access for a clearly shown, user-approved audio session.',
      permission: Permission.microphone,
      icon: Icons.mic_none_rounded,
    ),
    _PermissionItem(
      title: 'Kids Orbit notifications',
      description: 'Allow notifications sent by Kids Orbit. This does not grant access to SMS or WhatsApp notifications.',
      permission: Permission.notification,
      icon: Icons.notifications_active_outlined,
    ),
  ];

  bool _loading = true;
  bool _requesting = false;
  bool _complete = false;
  bool _proceeded = false;
  bool _notificationAccessGranted = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatuses();
  }

  Future<void> _refreshStatuses() async {
    final statuses = await Future.wait(_items.map((item) => item.permission.status));
    var notificationAccess = false;
    try {
      notificationAccess =
          await _notificationAccessChannel.invokeMethod<bool>('isEnabled') ?? false;
    } on PlatformException {
      notificationAccess = false;
    } on MissingPluginException {
      notificationAccess = false;
    }
    if (!mounted) return;
    final setupWasComplete = _complete || _proceeded;
    setState(() {
      for (var i = 0; i < _items.length; i++) {
        _items[i].status = statuses[i];
      }
      _notificationAccessGranted = notificationAccess;
      _loading = false;
      _complete = arePermissionsComplete(
        _items.map((item) => item.status?.isGranted == true),
        _notificationAccessGranted,
      );
      if (!_complete && setupWasComplete) {
        _proceeded = false;
        _message = 'A permission is no longer enabled. Review the list before continuing.';
      } else if (_complete && setupWasComplete) {
        _message = null;
      }
    });
  }

  Future<void> _requestAllRuntimePermissions() async {
    if (_requesting) return;
    final pending = permissionsNeedingRequest<_PermissionItem>(
      _items,
      (item) => item.status?.isGranted == true,
    );
    if (pending.isEmpty) return;

    setState(() {
      _requesting = true;
      _message = null;
    });
    try {
      // Request every missing runtime permission in one setup action.
      // Android may still display separate system dialogs for different groups.
      final results = await pending
          .map((item) => item.permission)
          .toList()
          .request();
      if (!mounted) return;

      final blocked = <String>[];
      final denied = <String>[];
      setState(() {
        for (final item in pending) {
          final status = results[item.permission];
          if (status != null) item.status = status;
          if (status?.isPermanentlyDenied == true || status?.isRestricted == true) {
            blocked.add(item.title);
          } else if (status?.isGranted != true) {
            denied.add(item.title);
          }
        }
        _complete = arePermissionsComplete(
          _items.map((entry) => entry.status?.isGranted == true),
          _notificationAccessGranted,
        );
        if (blocked.isNotEmpty) {
          _message = '${blocked.join(', ')} is blocked by Android. Open app settings if you want to change it.';
        } else if (denied.isNotEmpty) {
          _message = '${denied.join(', ')} was not allowed. You can review and request missing permissions again.';
        }
      });
    } catch (error) {
      if (mounted) setState(() => _message = 'Could not request permissions: $error');
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _openSettings() async {
    await openAppSettings();
  }

  Future<void> _openNotificationAccessSettings() async {
    try {
      await _notificationAccessChannel.invokeMethod<void>('openSettings');
    } on PlatformException catch (error) {
      if (mounted) setState(() => _message = 'Could not open Notification Access settings: ${error.message}');
    } on MissingPluginException {
      if (mounted) setState(() => _message = 'Notification Access is available in the Android Kids build.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: _pageBackground,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_proceeded) {
      return Scaffold(
        backgroundColor: _pageBackground,
        appBar: AppBar(
          title: const Text('Setup summary'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => setState(() => _proceeded = false),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.check_circle_rounded, color: _success, size: 64),
            const SizedBox(height: 16),
            const Text('Permissions enabled', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            const Text(
              'The permissions listed below are enabled. Kids Orbit remains visible on this device. This confirms Android access only; it does not mean live location, notification forwarding or camera/microphone streaming is active.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, height: 1.5),
            ),
            const SizedBox(height: 22),
            for (final item in _items)
              ListTile(
                leading: Icon(
                  item.status?.isGranted == true ? Icons.check_circle_rounded : Icons.cancel_outlined,
                  color: item.status?.isGranted == true ? _success : Colors.orangeAccent,
                ),
                title: Text(item.title),
                subtitle: Text(item.status?.isGranted == true ? 'Allowed' : 'Not allowed'),
              ),
            ListTile(
              leading: Icon(
                _notificationAccessGranted ? Icons.check_circle_rounded : Icons.cancel_outlined,
                color: _notificationAccessGranted ? _success : Colors.orangeAccent,
              ),
              title: const Text('Notification Access'),
              subtitle: Text(_notificationAccessGranted ? 'Enabled in Android settings' : 'Not enabled'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => setState(() => _proceeded = false),
              child: const Text('Review permissions'),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBar(
        title: const Text('Kids Orbit permission setup'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          const Icon(Icons.shield_rounded, size: 62, color: Color(0xFFFFD45A)),
          const SizedBox(height: 14),
          const Text(
            'Review device permissions',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap Allow on each permission separately. Android controls the actual prompt. Camera and microphone permissions are one-time Android runtime grants: after Allow, they are reused without another system permission prompt while still granted. Android may revoke them if the user changes settings or the OS resets unused permissions. Screen sharing is different and always needs Android approval for each session.',
            style: TextStyle(color: Colors.white60, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          for (final item in _items) _permissionCard(item),
          FilledButton.icon(
            onPressed: _requesting || _items.every((item) => item.status?.isGranted == true)
                ? null
                : _requestAllRuntimePermissions,
            icon: _requesting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.verified_user_outlined),
            label: Text(_requesting ? 'Requesting permissions…' : 'Request all missing permissions'),
          ),
          const SizedBox(height: 8),
          const Text(
            'One tap requests all missing runtime permissions. Android may show separate system prompts. Notification Access is a special setting and must be enabled separately below. Screen sharing is approved by Android each time it starts.',
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.45),
          ),
          const SizedBox(height: 12),
          _notificationAccessCard(),
          if (_message != null) ...[
            const SizedBox(height: 10),
            Text(_message!, style: const TextStyle(color: Color(0xFFFFC078), height: 1.4)),
            if (_items.any((item) => item.status?.isPermanentlyDenied == true || item.status?.isRestricted == true))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Open Android app settings'),
                ),
              ),
          ],
          const SizedBox(height: 18),
          if (_complete)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _success.withOpacity(.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _success.withOpacity(.5)),
              ),
              child: const Column(
                children: [
                  Icon(Icons.check_circle_rounded, color: _success, size: 38),
                  SizedBox(height: 8),
                  Text('Permission setup complete', style: TextStyle(color: _success, fontWeight: FontWeight.bold)),
                  SizedBox(height: 5),
                  Text(
                    'Kids Orbit will remain visible. Camera, microphone and screen sharing sessions must be clearly indicated and follow Android controls.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12),
                  ),
                ],
              ),
            ),
          if (_complete) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                if (widget.onComplete != null) {
                  widget.onComplete!.call();
                } else {
                  setState(() => _proceeded = true);
                }
              },
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Proceed'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _refreshStatuses,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Recheck permissions'),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Notification Access is a powerful Android setting. If enabled, Android allows the app to receive notification content from apps you choose to monitor. This setup currently checks the access switch only; it does not yet forward SMS or WhatsApp message text to the Parent App.',
            style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.45),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _openSettings,
            child: const Text('Manage Kids Orbit permissions in Android settings'),
          ),
        ],
      ),
    );
  }

  Widget _notificationAccessCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panelBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _notificationAccessGranted ? _success.withOpacity(.65) : Colors.white12,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notifications_active_outlined,
            color: _notificationAccessGranted ? _success : const Color(0xFF8EAEFF),
            size: 26,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Notification Access', style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                Text(
                  'Open Android special access settings and explicitly enable Kids Orbit to read notification previews. You can turn this off anytime.',
                  style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4),
                ),
                SizedBox(height: 8),
              ],
            ),
          ),
          if (_notificationAccessGranted)
            const Icon(Icons.check_circle_rounded, color: _success)
          else
            TextButton(
              onPressed: _requesting ? null : _openNotificationAccessSettings,
              child: const Text('Open'),
            ),
        ],
      ),
    );
  }

  Widget _permissionCard(_PermissionItem item) {
    final granted = item.status?.isGranted == true;
    final statusText = granted
        ? 'ALLOWED'
        : item.status?.isPermanentlyDenied == true
            ? 'BLOCKED IN SETTINGS'
            : item.status?.isRestricted == true
                ? 'RESTRICTED'
                : 'NOT ALLOWED';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panelBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: granted ? _success.withOpacity(.65) : Colors.white12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, color: granted ? _success : const Color(0xFF8EAEFF), size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(item.description, style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.4)),
              const SizedBox(height: 8),
              Text(statusText, style: TextStyle(
                color: granted ? _success : Colors.orangeAccent,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: .8,
              )),
            ]),
          ),
          if (granted)
            const Icon(Icons.check_circle_rounded, color: _success)
          else
            const Icon(Icons.radio_button_unchecked_rounded, color: Colors.white38),
        ],
      ),
    );
  }
}

class _PermissionItem {
  final String title;
  final String description;
  final Permission permission;
  final IconData icon;
  PermissionStatus? status;

  _PermissionItem({
    required this.title,
    required this.description,
    required this.permission,
    required this.icon,
  });
}
