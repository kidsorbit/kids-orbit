import 'dart:async';

import 'kids_orbit_api.dart';

/// Foreground-only command receiver. It never starts camera, microphone,
/// location or screen capture. Those require a dedicated, visible,
/// user-approved Android session handler.
class ChildCommandWorker {
  ChildCommandWorker({required this.onStatus});

  final void Function(String status) onStatus;
  Timer? _timer;
  bool _running = false;
  bool _busy = false;

  void start() {
    if (_running) return;
    _running = true;
    onStatus('Connected: waiting for parent commands while this app is open.');
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _poll() async {
    if (!_running || _busy) return;
    _busy = true;
    try {
      final commands = await KidsOrbitPairing.pollCommands(waitSeconds: 10);
      for (final command in commands) {
        if (!_running) break;
        final id = command['id']?.toString() ?? '';
        final kind = command['kind']?.toString() ?? '';
        if (id.isEmpty) continue;

        if (kind == 'SYNC_NOW') {
          await KidsOrbitPairing.reportCommandResult(
            commandId: id,
            success: true,
            detail: 'Foreground command receiver checked the queue.',
          );
          onStatus('Last command: SYNC_NOW completed.');
        } else {
          await KidsOrbitPairing.reportCommandResult(
            commandId: id,
            success: false,
            detail: 'This command is not enabled. Camera, microphone, location and screen sharing require a separate visible Android approval flow.',
          );
          onStatus('Unsupported command safely rejected: $kind.');
        }
      }
    } catch (error) {
      onStatus('Command connection issue: $error');
    } finally {
      _busy = false;
    }
  }
}
