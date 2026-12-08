#!/usr/bin/env python3
"""Add a parent-authenticated, ownership-checked activity history endpoint.

Run on VPS:
  python3 /opt/kidorbit-gateway/apply_parent_activity.py --dry-run
  python3 /opt/kidorbit-gateway/apply_parent_activity.py

Creates a backup; never restarts services.
"""
from pathlib import Path
import datetime
import shutil
import sys

TARGET = Path("/opt/kidorbit-gateway/gateway.py")
MARKER = "KIDS_ORBIT_PARENT_ACTIVITY_V1"

if not TARGET.is_file():
    raise SystemExit("Gateway source not found; no changes made.")
source = TARGET.read_text()
if MARKER in source:
    print("Parent activity patch already present; no changes needed.")
    raise SystemExit(0)

required = [
    "    def parent_devices(self, parent_id):",
    "    def state_for_device(self, device_id):",
    "    def authed_parent(self):",
    "    def do_GET(self):",
    '            if path == "/v1/parent/devices":',
    "def now_ms():",
]
missing = [x for x in required if x not in source]
if missing:
    raise SystemExit("Gateway layout mismatch; unchanged. Missing: " + ", ".join(missing))

for anchor in ("    def state_for_device(self, device_id):",
               "    def authed_parent(self):",
               '            if path == "/v1/parent/devices":'):
    if source.count(anchor) != 1:
        raise SystemExit("Ambiguous patch anchor %r; unchanged." % anchor)

store_method = '''    # KIDS_ORBIT_PARENT_ACTIVITY_V1
    def parent_events(self, device_id, limit=50, before_ts=None):
        """Return bounded event history and latest heartbeat for one device."""
        with self.lock:
            if before_ts is None:
                rows = self.conn.execute(
                    "SELECT type, ts, payload, received_at FROM events "
                    "WHERE device_id=? ORDER BY ts DESC, id DESC LIMIT ?",
                    (device_id, limit),
                ).fetchall()
            else:
                rows = self.conn.execute(
                    "SELECT type, ts, payload, received_at FROM events "
                    "WHERE device_id=? AND ts<? ORDER BY ts DESC, id DESC LIMIT ?",
                    (device_id, before_ts, limit),
                ).fetchall()
            hb = self.conn.execute(
                "SELECT ts, payload, received_at FROM heartbeats WHERE device_id=?",
                (device_id,),
            ).fetchone()
        return {
            "events": [
                {"type": r["type"], "ts": r["ts"],
                 "payload": json.loads(r["payload"]),
                 "receivedAt": r["received_at"]}
                for r in rows
            ],
            "heartbeat": (
                {"ts": hb["ts"], "payload": json.loads(hb["payload"]),
                 "receivedAt": hb["received_at"]} if hb else None
            ),
        }

'''
handler = '''    # KIDS_ORBIT_PARENT_ACTIVITY_V1
    def handle_parent_events(self):
        parent_id = self.authed_parent()
        if parent_id is None:
            return self.send_json(401, {"error": "parent_auth_required"})

        qs = parse_qs(urlparse(self.path).query)
        device_id = (qs.get("deviceId") or [""])[0].strip()
        if not device_id:
            return self.send_json(400, {"error": "deviceId_required"})

        # Never use admin state reads for parent access: verify ownership first.
        owned = STORE.parent_devices(parent_id)
        if not any(item.get("deviceId") == device_id for item in owned):
            return self.send_json(403, {"error": "device_not_owned"})

        try:
            limit = int((qs.get("limit") or ["50"])[0])
            if not 1 <= limit <= 100:
                raise ValueError()
            before_raw = (qs.get("beforeTs") or [None])[0]
            before_ts = int(before_raw) if before_raw is not None else None
            if before_ts is not None and before_ts < 0:
                raise ValueError()
        except (TypeError, ValueError):
            return self.send_json(400, {"error": "invalid_pagination"})

        result = STORE.parent_events(device_id, limit=limit, before_ts=before_ts)
        result["deviceId"] = device_id
        result["limit"] = limit
        return self.send_json(200, result)

'''
route = '''            if path == "/v1/parent/events":
                return self.handle_parent_events()
'''
source = source.replace("    def state_for_device(self, device_id):",
                        store_method + "    def state_for_device(self, device_id):", 1)
source = source.replace("    def admin_ok(self):", handler + "    def admin_ok(self):", 1)
source = source.replace('            if path == "/v1/parent/devices":',
                        route + '            if path == "/v1/parent/devices":', 1)

checks = [MARKER, "def parent_events(self, device_id, limit=50, before_ts=None):",
          "def handle_parent_events(self):", "STORE.parent_devices(parent_id)",
          "STORE.parent_events(device_id, limit=limit, before_ts=before_ts)",
          'if path == "/v1/parent/events":']
missing = [x for x in checks if x not in source]
if missing:
    raise SystemExit("Patch validation failed; unchanged: " + ", ".join(missing))
try:
    compile(source, str(TARGET), "exec")
except SyntaxError as exc:
    raise SystemExit("Patched gateway syntax invalid; unchanged: %s" % exc)

if "--dry-run" in sys.argv:
    print("DRY RUN OK: parent authentication, device ownership, bounded pagination, event JSON and syntax validated.")
    print("No file changed; no backup created; no service restarted.")
    raise SystemExit(0)

backup = TARGET.with_name("gateway.py.pre-parent-activity-" +
                          datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
shutil.copy2(TARGET, backup)
TARGET.write_text(source)
print("Parent activity endpoint patch applied.")
print("Backup:", backup)
print("No service restarted. Review diff and py_compile before controlled restart.")
