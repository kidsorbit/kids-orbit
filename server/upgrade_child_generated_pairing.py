#!/usr/bin/env python3
"""Safely upgrade Kids Orbit gateway to child-generated pairing codes.

Run with --dry-run first. Run with --apply only after reviewing the diff.
The script creates a timestamped backup before writing the gateway.
"""
import argparse
import difflib
import pathlib
import re
import shutil
import sys
import time

TARGET = pathlib.Path("/opt/kidorbit-gateway/gateway.py")

def patch(source: str) -> str:
    migration_anchor = """            for table in ('codes', 'devices'):
                cols = {r[1] for r in self.conn.execute(f'PRAGMA table_info({table})')}
                if 'parent_id' not in cols:
                    self.conn.execute(f'ALTER TABLE {table} ADD COLUMN parent_id INTEGER')
            self.conn.commit()
"""
    migration_replacement = """            for table in ('codes', 'devices'):
                cols = {r[1] for r in self.conn.execute(f'PRAGMA table_info({table})')}
                if 'parent_id' not in cols:
                    self.conn.execute(f'ALTER TABLE {table} ADD COLUMN parent_id INTEGER')
            code_cols = {r[1] for r in self.conn.execute('PRAGMA table_info(codes)')}
            if 'device_id' not in code_cols:
                self.conn.execute('ALTER TABLE codes ADD COLUMN device_id TEXT')
            if 'device_label' not in code_cols:
                self.conn.execute('ALTER TABLE codes ADD COLUMN device_label TEXT')
            self.conn.commit()
"""
    if source.count(migration_anchor) != 1:
        raise RuntimeError("Could not uniquely locate the database migration block.")
    source = source.replace(migration_anchor, migration_replacement, 1)

    store_anchor = """    def pair(self, code, device_id, device_label):
"""
    store_methods = '''    def create_child_code(self, device_id, device_label, ttl_minutes=10):
        """Create a short-lived code owned by one child installation."""
        code = self.create_code(
            child_label=device_label, ttl_minutes=ttl_minutes, parent_id=None
        )
        with self.lock:
            self.conn.execute(
                "UPDATE codes SET device_id=?, device_label=? WHERE code=?",
                (device_id, device_label, code),
            )
            self.conn.commit()
        return code

    def claim_child_code(self, code, parent_id):
        """Atomically claim a child-generated code for the signed-in parent."""
        with self.lock:
            row = self.conn.execute(
                "SELECT * FROM codes WHERE code=?", (code,)
            ).fetchone()
            if row is None or not row["device_id"]:
                return None, "unknown_code"
            if row["parent_id"] is not None:
                if row["parent_id"] == parent_id and row["token"]:
                    return {
                        "deviceId": row["device_id"],
                        "deviceLabel": row["device_label"] or row["child_label"] or "Child device",
                        "childLabel": row["child_label"] or "",
                    }, None
                return None, "code_already_used"
            if row["expires_at"] is not None and row["expires_at"] < now_ms():
                return None, "expired_code"
            token = secrets.token_urlsafe(32)
            label = (row["device_label"] or row["child_label"] or "Child device")[:80]
            self.conn.execute(
                "INSERT INTO devices(token, device_id, device_label, child_label, paired_at, parent_id) "
                "VALUES (?,?,?,?,?,?)",
                (token, row["device_id"], label, row["child_label"], now_ms(), parent_id),
            )
            self.conn.execute(
                "UPDATE codes SET consumed_by=?, token=?, parent_id=? WHERE code=?",
                (row["device_id"], token, parent_id, code),
            )
            self.conn.commit()
            return {
                "deviceId": row["device_id"],
                "deviceLabel": label,
                "childLabel": row["child_label"] or "",
            }, None

    def child_pairing_status(self, code, device_id):
        """Only the installation that created a code can retrieve its token."""
        with self.lock:
            row = self.conn.execute(
                "SELECT * FROM codes WHERE code=?", (code,)
            ).fetchone()
            if row is None or not row["device_id"] or row["device_id"] != device_id:
                return None, "unknown_code"
            if row["token"] and row["consumed_by"] == device_id:
                return {"status": "paired", "deviceToken": row["token"]}, None
            if row["expires_at"] is not None and row["expires_at"] < now_ms():
                return None, "expired_code"
            return {"status": "pending"}, None

'''
    if source.count(store_anchor) != 1:
        raise RuntimeError("Could not uniquely locate Store.pair().")
    source = source.replace(store_anchor, store_methods + store_anchor, 1)

    parent_route_anchor = """            if path == "/v1/parent/pairing-codes":
"""
    parent_route = '''            if path == "/v1/parent/pair-device":
                parent_id = self.authed_parent()
                if parent_id is None:
                    return self.send_json(401, {"error": "parent_auth_required"})
                body = self.read_json()
                code = body.get("pairingCode")
                if not (isinstance(code, str) and len(code) == 6 and code.isdigit()):
                    return self.send_json(400, {"error": "pairingCode must be 6 digits"})
                device, err = STORE.claim_child_code(code, parent_id)
                if err:
                    return self.send_json(403, {"error": err})
                return self.send_json(200, {"ok": True, "device": device})
'''
    if source.count(parent_route_anchor) != 1:
        raise RuntimeError("Could not uniquely locate parent pairing route.")
    source = source.replace(parent_route_anchor, parent_route + parent_route_anchor, 1)

    child_route_anchor = """            if path == "/v1/devices/pair":
                return self.handle_pair()
"""
    child_routes = '''            if path == "/v1/devices/pairing-codes":
                body = self.read_json()
                device_id = body.get("deviceId")
                label = body.get("deviceLabel", "Child device")
                if not isinstance(device_id, str) or not device_id.strip() or len(device_id) > 128:
                    return self.send_json(400, {"error": "deviceId required"})
                if not isinstance(label, str):
                    return self.send_json(400, {"error": "deviceLabel must be text"})
                try:
                    code = STORE.create_child_code(device_id.strip(), label.strip()[:80] or "Child device", 10)
                except Exception:
                    return self.send_json(503, {"error": "could_not_create_pairing_code"})
                return self.send_json(200, {"code": code, "expiresInSeconds": 600})
            if path == "/v1/devices/pairing-status":
                body = self.read_json()
                code = body.get("pairingCode")
                device_id = body.get("deviceId")
                if not (isinstance(code, str) and len(code) == 6 and code.isdigit()):
                    return self.send_json(400, {"error": "pairingCode must be 6 digits"})
                if not isinstance(device_id, str) or not device_id:
                    return self.send_json(400, {"error": "deviceId required"})
                result, err = STORE.child_pairing_status(code, device_id)
                if err:
                    return self.send_json(403, {"error": err})
                return self.send_json(200, result)
'''
    if source.count(child_route_anchor) != 1:
        raise RuntimeError("Could not uniquely locate the child pairing route.")
    source = source.replace(child_route_anchor, child_routes + child_route_anchor, 1)

    return source

def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--dry-run", action="store_true")
    group.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    if not TARGET.is_file():
        sys.exit(f"Gateway not found: {TARGET}")
    original = TARGET.read_text(encoding="utf-8")
    updated = patch(original)
    compile(updated, str(TARGET), "exec")

    if original == updated:
        print("No changes generated.")
        return
    diff = "".join(difflib.unified_diff(
        original.splitlines(True), updated.splitlines(True),
        fromfile="gateway.py (current)", tofile="gateway.py (child-generated pairing)"
    ))
    if args.dry_run:
        print(diff)
        print("\nDRY RUN OK: Python syntax compiles. No files were changed.")
        return

    backup = TARGET.with_name(f"gateway.py.backup-{time.strftime('%Y%m%d-%H%M%S')}")
    shutil.copy2(TARGET, backup)
    TARGET.write_text(updated, encoding="utf-8")
    print(f"Updated: {TARGET}")
    print(f"Backup:  {backup}")
    print("Python syntax check: OK. Restart the gateway service only after reviewing this result.")

if __name__ == "__main__":
    main()
