import 'dart:async';

import 'package:flutter/services.dart';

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

        if (kind == 'RING') {
          try {
            await SystemSound.play(SystemSoundType.alert);
            await KidsOrbitPairing.reportCommandResult(
              commandId: id,
              success: true,
              detail: 'Played one audible system alert while Kids Orbit was open.',
            );
            onStatus('Parent ring request: alert played.');
          } catch (error) {
            await KidsOrbitPairing.reportCommandResult(
              commandId: id,
              success: false,
              detail: 'Could not play the system alert: $error',
            );
            onStatus('Could not play parent ring request.');
          }
        } else {
          await KidsOrbitPairing.reportCommandResult(
            commandId: id,
            success: false,
            detail: kind == 'SYNC_NOW'
                ? 'A full device sync handler is not implemented yet.'
                : 'This command is not enabled. Camera, microphone, location and screen sharing require a separate visible Android approval flow.',
          );
          onStatus('Command safely rejected until its handler is ready: $kind.');
        }
      }
    } catch (error) {
      onStatus('Command connection issue: $error');
    } finally {
      _busy = false;
    }
  }
}
