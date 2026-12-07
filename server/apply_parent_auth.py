#!/usr/bin/env python3
"""Idempotent Kids Orbit parent-auth patch for gateway.py.

Run on the VPS as root: python3 /opt/kidorbit-gateway/apply_parent_auth.py
The script makes a timestamped backup and refuses unexpected source layouts.
"""
from pathlib import Path
import datetime
import re
import shutil
import sys

TARGET = Path("/opt/kidorbit-gateway/gateway.py")
if not TARGET.is_file():
    raise SystemExit("Gateway source not found; no changes made.")
source = TARGET.read_text()
if "KIDS_ORBIT_PARENT_AUTH_V1" in source:
    print("Parent auth patch already present; no changes needed.")
    raise SystemExit(0)

required = [
    'import hashlib\n',
    'CREATE TABLE IF NOT EXISTS heartbeats (',
    '    received_at INTEGER NOT NULL\n);\n"""',
    '    def pair(self, code, device_id, device_label):',
    '    def do_GET(self):',
    '    def do_POST(self):',
    '            if path == "/v1/devices/pair":',
    '            if path == "/health":',
]
missing = [x for x in required if x not in source]
if missing:
    raise SystemExit("Gateway layout differs from expected version; no changes made.")

# Fail closed: every source anchor used below must match exactly once.
anchors = [
    'import hashlib\n',
    '    received_at INTEGER NOT NULL\n);\n"""',
    '    token           TEXT\n);',
    '    paired_at    INTEGER NOT NULL\n);',
    '            self.conn.executescript(SCHEMA)\n            self.conn.commit()',
    '    def create_code(self, child_label=None, code=None, ttl_minutes=None):',
    '                " expires_at, consumed_by, token) VALUES (?,?,?,?,NULL,NULL)",\n                (code, child_label, now_ms(), expires),',
    '                " child_label, paired_at) VALUES (?,?,?,?,?)",\n                (token, device_id, device_label, row["child_label"], now_ms()),',
    '    def pair(self, code, device_id, device_label):',
    '            if path == "/health":',
    '            if path == "/v1/devices/pair":',
    '    def admin_ok(self):',
]
for anchor in anchors:
    count = source.count(anchor)
    if count != 1:
        raise SystemExit("Unexpected gateway source layout (anchor count %d); no changes made." % count)

source = source.replace('import hashlib\n', 'import hashlib\nimport hmac\n', 1)
source = source.replace(
    '    received_at INTEGER NOT NULL\n);\n"""',
    (
        "    received_at INTEGER NOT NULL\n);\n"
        "CREATE TABLE IF NOT EXISTS parent_users (\n"
        "    id INTEGER PRIMARY KEY AUTOINCREMENT,\n"
        "    email TEXT NOT NULL UNIQUE,\n"
        "    salt TEXT NOT NULL,\n"
        "    password_hash TEXT NOT NULL,\n"
        "    created_at INTEGER NOT NULL\n"
        ");\n"
        "CREATE TABLE IF NOT EXISTS parent_sessions (\n"
        "    token_hash TEXT PRIMARY KEY,\n"
        "    parent_id INTEGER NOT NULL,\n"
        "    created_at INTEGER NOT NULL,\n"
        "    expires_at INTEGER NOT NULL,\n"
        "    FOREIGN KEY(parent_id) REFERENCES parent_users(id)\n"
        ");\n"
        '"""'
    ),
    1
)

# Link pairing codes and paired devices to their owning parent account.
source = source.replace(
    "    token           TEXT\n);",
    "    token           TEXT,\n    parent_id       INTEGER\n);",
    1
)
source = source.replace(
    "    paired_at    INTEGER NOT NULL\n);",
    "    paired_at    INTEGER NOT NULL,\n    parent_id    INTEGER\n);",
    1
)
source = source.replace(
    "            self.conn.executescript(SCHEMA)\n            self.conn.commit()",
    "            self.conn.executescript(SCHEMA)\n"
    "            for table in ('codes', 'devices'):\n"
    "                cols = {r[1] for r in self.conn.execute(f'PRAGMA table_info({table})')}\n"
    "                if 'parent_id' not in cols:\n"
    "                    self.conn.execute(f'ALTER TABLE {table} ADD COLUMN parent_id INTEGER')\n"
    "            self.conn.commit()",
    1
)
source = source.replace(
    "    def create_code(self, child_label=None, code=None, ttl_minutes=None):",
    "    def create_code(self, child_label=None, code=None, ttl_minutes=None, parent_id=None):",
    1
)
source = source.replace(
    '                " expires_at, consumed_by, token) VALUES (?,?,?,?,NULL,NULL)",\n'
    '                (code, child_label, now_ms(), expires),',
    '                " expires_at, consumed_by, token, parent_id) VALUES (?,?,?,?,NULL,NULL,?)",\n'
    '                (code, child_label, now_ms(), expires, parent_id),',
    1
)
source = source.replace(
    '                " child_label, paired_at) VALUES (?,?,?,?,?)",\n'
    '                (token, device_id, device_label, row["child_label"], now_ms()),',
    '                " child_label, paired_at, parent_id) VALUES (?,?,?,?,?,?)",\n'
    '                (token, device_id, device_label, row["child_label"], now_ms(), row["parent_id"]),',
    1
)

store_methods = r'''
    # KIDS_ORBIT_PARENT_AUTH_V1
    def create_parent(self, email, password):
        email = email.strip().lower() if isinstance(email, str) else ""
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            raise ValueError("A valid email address is required")
        if not isinstance(password, str) or len(password) < 12 or len(password) > 256:
            raise ValueError("Password must be 12 to 256 characters")
        salt = secrets.token_bytes(16)
        digest = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt, 310000)
        with self.lock:
            count = self.conn.execute("SELECT COUNT(*) FROM parent_users").fetchone()[0]
            if count:
                raise ValueError("A parent account already exists")
            self.conn.execute(
                "INSERT INTO parent_users(email,salt,password_hash,created_at) VALUES(?,?,?,?)",
                (email, salt.hex(), digest.hex(), now_ms()),
            )
            self.conn.commit()

    def parent_login(self, email, password):
        email = email.strip().lower() if isinstance(email, str) else ""
        if not isinstance(password, str):
            return None
        with self.lock:
            row = self.conn.execute(
                "SELECT * FROM parent_users WHERE email=?", (email,)
            ).fetchone()
            if row is None:
                return None
            salt = bytes.fromhex(row["salt"])
            expected = bytes.fromhex(row["password_hash"])
        actual = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt, 310000)
        if not hmac.compare_digest(actual, expected):
            return None
        token = secrets.token_urlsafe(32)
        token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
        created = now_ms()
        expires = created + 30 * 24 * 60 * 60 * 1000
        with self.lock:
            self.conn.execute(
                "INSERT INTO parent_sessions(token_hash,parent_id,created_at,expires_at) VALUES(?,?,?,?)",
                (token_hash, row["id"], created, expires),
            )
            self.conn.commit()
        return token

    def parent_for_token(self, token):
        if not isinstance(token, str) or not token:
            return None
        token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
        with self.lock:
            row = self.conn.execute(
                "SELECT parent_id,expires_at FROM parent_sessions WHERE token_hash=?",
                (token_hash,),
            ).fetchone()
            if row is None:
                return None
            if row["expires_at"] <= now_ms():
                self.conn.execute("DELETE FROM parent_sessions WHERE token_hash=?", (token_hash,))
                self.conn.commit()
                return None
            return row["parent_id"]

    def parent_devices(self, parent_id):
        with self.lock:
            rows = self.conn.execute(
                "SELECT device_id, device_label, child_label, paired_at "
                "FROM devices WHERE parent_id=? ORDER BY paired_at DESC",
                (parent_id,),
            ).fetchall()
        return [
            {
                "deviceId": r["device_id"],
                "deviceLabel": r["device_label"],
                "childLabel": r["child_label"],
                "pairedAt": r["paired_at"],
            }
            for r in rows
        ]
'''
source = source.replace(
    '    def pair(self, code, device_id, device_label):',
    store_methods + '\n    def pair(self, code, device_id, device_label):', 1
)

get_routes = r'''
            if path == "/v1/parent/devices":
                parent_id = self.authed_parent()
                if parent_id is None:
                    return self.send_json(401, {"error": "parent_auth_required"})
                return self.send_json(200, {"devices": STORE.parent_devices(parent_id)})
'''
source = source.replace(
    '            if path == "/health":',
    get_routes + '            if path == "/health":', 1
)

post_routes = r'''
            if path == "/v1/parent/login":
                body = self.read_json()
                token = STORE.parent_login(body.get("email"), body.get("password"))
                if token is None:
                    return self.send_json(401, {"error": "invalid_credentials"})
                return self.send_json(200, {"sessionToken": token, "expiresInSeconds": 2592000})
            if path == "/v1/parent/pairing-codes":
                parent_id = self.authed_parent()
                if parent_id is None:
                    return self.send_json(401, {"error": "parent_auth_required"})
                body = self.read_json()
                label = body.get("childLabel")
                if label is not None and not isinstance(label, str):
                    return self.send_json(400, {"error": "childLabel must be text"})
                ttl = body.get("ttlMinutes", 10)
                try:
                    ttl = int(ttl)
                    if not 1 <= ttl <= 10:
                        raise ValueError()
                    code = STORE.create_code(child_label=(label or "")[:80], ttl_minutes=ttl, parent_id=parent_id)
                except (ValueError, TypeError):
                    return self.send_json(400, {"error": "ttlMinutes must be between 1 and 10"})
                return self.send_json(200, {"code": code, "expiresAt": now_ms() + ttl * 60000})
            if path == "/admin/parents":
                if not self.admin_ok():
                    return self.send_json(403, {"error": "bad_admin_key"})
                body = self.read_json()
                try:
                    STORE.create_parent(body.get("email"), body.get("password"))
                except ValueError as exc:
                    return self.send_json(400, {"error": str(exc)})
                return self.send_json(201, {"ok": True})
'''
source = source.replace(
    '            if path == "/v1/devices/pair":',
    post_routes + '            if path == "/v1/devices/pair":', 1
)

auth_method = r'''
    def authed_parent(self):
        header = self.headers.get("Authorization", "")
        scheme, _, token = header.partition(" ")
        if scheme.lower() != "bearer" or not token:
            return None
        return STORE.parent_for_token(token)

'''
source = source.replace(
    '    def admin_ok(self):',
    auth_method + '    def admin_ok(self):', 1
)

# Validate the transformed source before touching the live gateway.
postconditions = [
    "KIDS_ORBIT_PARENT_AUTH_V1",
    "CREATE TABLE IF NOT EXISTS parent_users",
    "CREATE TABLE IF NOT EXISTS parent_sessions",
    "parent_id INTEGER",
    "def parent_login(self, email, password):",
    "def parent_for_token(self, token):",
    "def parent_devices(self, parent_id):",
    'if path == "/v1/parent/login":',
    'if path == "/v1/parent/pairing-codes":',
    'if path == "/v1/parent/devices":',
    'code = STORE.create_code(child_label=(label or "")[:80], ttl_minutes=ttl, parent_id=parent_id)',
    'row["parent_id"]',
]
missing_after = [x for x in postconditions if x not in source]
if missing_after:
    raise SystemExit("Patch validation failed (%d checks); live gateway unchanged." % len(missing_after))
try:
    compile(source, str(TARGET), "exec")
except SyntaxError as exc:
    raise SystemExit("Patched gateway syntax invalid; live gateway unchanged: %s" % exc)

if "--dry-run" in sys.argv:
    print("DRY RUN OK: source anchors, ownership links, routes and Python syntax validated.")
    print("Live gateway unchanged; no backup or service restart performed.")
    raise SystemExit(0)

backup = TARGET.with_name("gateway.py.pre-parent-auth-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
shutil.copy2(TARGET, backup)
TARGET.write_text(source)
print("Parent authentication patch applied.")
print("Backup created:", backup)
print("Next: run py_compile and restart only after reviewing the patch.")
