#!/usr/bin/env python3
"""Fail-closed patch adding authenticated parent command enqueueing.

Run on the VPS:
  python3 /opt/kidorbit-gateway/apply_parent_commands.py --dry-run
  python3 /opt/kidorbit-gateway/apply_parent_commands.py

The script edits only gateway.py, creates a timestamped backup, and never
restarts services. Review the diff and run the gateway's checks separately.
"""
from pathlib import Path
import datetime
import shutil
import sys

TARGET = Path("/opt/kidorbit-gateway/gateway.py")
MARKER = "KIDS_ORBIT_PARENT_COMMANDS_V1"

if not TARGET.is_file():
    raise SystemExit("Gateway source not found; no changes made.")

source = TARGET.read_text()
if MARKER in source:
    print("Parent commands patch already present; no changes needed.")
    raise SystemExit(0)

required = [
    "    def authed_parent(self):",
    "    def admin_ok(self):",
    '            if path == "/v1/devices/pair":',
    "    def parent_devices(self, parent_id):",
    "    def queue_command(self, device_id, kind, args=None):",
    "COMMAND_KINDS",
]
missing = [item for item in required if item not in source]
if missing:
    raise SystemExit(
        "Gateway layout does not match the expected parent-auth/queue API; "
        "no changes made. Missing: " + ", ".join(missing)
    )

# Refuse ambiguous edits. This makes the patch safe to re-run and fail closed
# if the VPS gateway has drifted from the reviewed source layout.
for anchor in (
    "    def authed_parent(self):",
    "    def admin_ok(self):",
    '            if path == "/v1/devices/pair":',
):
    if source.count(anchor) != 1:
        raise SystemExit("Unexpected anchor count for %r; no changes made." % anchor)

handler = '''    # KIDS_ORBIT_PARENT_COMMANDS_V1
    def handle_parent_command(self):
        parent_id = self.authed_parent()
        if parent_id is None:
            return self.send_json(401, {"error": "parent_auth_required"})

        body = self.read_json()
        device_id = body.get("deviceId")
        kind = body.get("kind")
        args = body.get("args", {})

        if not isinstance(device_id, str) or not device_id.strip():
            return self.send_json(400, {"error": "deviceId_required"})
        if not isinstance(kind, str) or kind not in COMMAND_KINDS:
            return self.send_json(
                400,
                {"error": "unsupported_command", "kinds": sorted(COMMAND_KINDS)},
            )
        if not isinstance(args, dict):
            return self.send_json(400, {"error": "args_must_be_object"})

        # Ownership is checked before queue_command: that storage method is
        # intentionally not trusted to enforce parent authorization.
        owned = STORE.parent_devices(parent_id)
        if not any(item.get("deviceId") == device_id for item in owned):
            return self.send_json(403, {"error": "device_not_owned"})

        command_id = STORE.queue_command(device_id, kind, args)
        if not command_id:
            return self.send_json(503, {"error": "command_queue_unavailable"})
        return self.send_json(202, {"id": str(command_id)})

'''

route = '''            if path == "/v1/parent/commands":
                return self.handle_parent_command()
'''

source = source.replace(
    "    def admin_ok(self):",
    handler + "    def admin_ok(self):",
    1,
)
source = source.replace(
    '            if path == "/v1/devices/pair":',
    route + '            if path == "/v1/devices/pair":',
    1,
)

checks = [
    MARKER,
    "def handle_parent_command(self):",
    "parent_id = self.authed_parent()",
    "owned = STORE.parent_devices(parent_id)",
    "if not any(item.get(\"deviceId\") == device_id for item in owned):",
    "STORE.queue_command(device_id, kind, args)",
    'if path == "/v1/parent/commands":',
    'return self.send_json(202, {"id": str(command_id)})',
]
missing_after = [item for item in checks if item not in source]
if missing_after:
    raise SystemExit("Patch validation failed; live gateway unchanged.")

try:
    compile(source, str(TARGET), "exec")
except SyntaxError as exc:
    raise SystemExit("Patched gateway has invalid Python syntax; unchanged: %s" % exc)

if "--dry-run" in sys.argv:
    print("DRY RUN OK: parent auth, ownership guard, command allowlist, route and syntax validated.")
    print("No file changed, no backup created, and no service restarted.")
    raise SystemExit(0)

backup = TARGET.with_name(
    "gateway.py.pre-parent-commands-" +
    datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
)
shutil.copy2(TARGET, backup)
TARGET.write_text(source)
print("Parent command endpoint patch applied.")
print("Backup created:", backup)
print("No service was restarted. Review the diff and run py_compile before a controlled restart.")
