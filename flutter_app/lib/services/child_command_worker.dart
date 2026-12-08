import 'dart:async';

import 'package:flutter/services.dart';

import 'kids_orbit_api.dart';

/// Foreground-only command receiver. It never starts camera, microphone,
/// location or screen capture. Those require a dedicated, visible,
/// user-approved Android session handler.
class ChildCommandWorker {
  ChildCommandWorker({required this.onStatus, required this.onSessionRequest});

  final void Function(String status) onStatus;
  final Future<bool> Function(String kind) onSessionRequest;

  static const _sessionRequestKinds = <String>{
    'START_CAMERA', 'SWITCH_CAMERA', 'START_AUDIO', 'START_SCREEN_SHARE',
  };
  Timer? _timer;
  Timer? _heartbeatTimer;
  bool _running = false;
  bool _busy = false;
  bool _heartbeatBusy = false;

  void start() {
    if (_running) return;
    _running = true;
    onStatus('Kids Orbit is active. Parent commands are checked while this app is open.');
    unawaited(_reportAppState('foreground'));
    _poll();
    _sendHeartbeat();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    _heartbeatTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _sendHeartbeat(),
    );
  }

  void stop() {
    if (!_running) return;
    // Best-effort only: Android may suspend the app immediately after pause.
    unawaited(_reportAppState('background', reportFailure: false));
    _running = false;
    _timer?.cancel();
    _timer = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  Future<void> _reportAppState(
    String state, {
    bool reportFailure = true,
  }) async {
    try {
      await KidsOrbitPairing.reportAppState(state);
    } catch (error) {
      if (reportFailure && _running) {
        onStatus('Activity status sync unavailable: $error');
      }
    }
  }

  Future<void> _sendHeartbeat() async {
    if (!_running || _heartbeatBusy) return;
    _heartbeatBusy = true;
    try {
      await KidsOrbitPairing.reportHeartbeat();
    } catch (error) {
      if (_running) onStatus('Device status sync unavailable: $error');
    } finally {
      _heartbeatBusy = false;
    }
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
        } else if (_sessionRequestKinds.contains(kind)) {
          // Parent requests never activate a sensor. The child must make an
          // explicit choice in a visible dialog on this device.
          var approved = false;
          try {
            approved = await onSessionRequest(kind);
          } catch (error) {
            onStatus('Could not show the session approval request: $error');
          }
          await KidsOrbitPairing.reportCommandResult(
            commandId: id,
            success: false,
            detail: approved
                ? 'Child approved the request, but the visible Android capture/session handler is not implemented yet. No camera, microphone or screen capture was started.'
                : 'Child declined the request or the approval screen was unavailable. No sensor was activated.',
          );
          onStatus(approved
              ? 'Request approved, but session is not available yet; no capture started.'
              : 'Request declined or unavailable; no capture started.');
        } else {
          await KidsOrbitPairing.reportCommandResult(
            commandId: id,
            success: false,
            detail: kind == 'SYNC_NOW'
                ? 'A full device sync handler is not implemented yet.'
                : 'This command is not enabled. No device sensor was activated.',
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
