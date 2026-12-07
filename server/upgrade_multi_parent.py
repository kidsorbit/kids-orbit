#!/usr/bin/env python3
"""Upgrade Kids Orbit parent auth from single-account to multi-account registration.

Run on the VPS as root:
  python3 /opt/kidorbit-gateway/upgrade_multi_parent.py --dry-run
  python3 /opt/kidorbit-gateway/upgrade_multi_parent.py

This adds rate-limited public registration. Email verification is NOT included;
do not treat this as Play Store production-ready until verification/recovery,
privacy disclosures and abuse controls are completed.
"""
from pathlib import Path
import datetime
import shutil
import sys

TARGET = Path("/opt/kidorbit-gateway/gateway.py")
MARKER = "KIDS_ORBIT_MULTI_PARENT_V1"

if not TARGET.is_file():
    raise SystemExit("Gateway source not found; no changes made.")

source = TARGET.read_text()
if MARKER in source:
    print("Multi-parent upgrade already present; no changes needed.")
    raise SystemExit(0)

anchors = [
    'CREATE TABLE IF NOT EXISTS parent_sessions (',
    '    FOREIGN KEY(parent_id) REFERENCES parent_users(id)\n);',
    '            count = self.conn.execute("SELECT COUNT(*) FROM parent_users").fetchone()[0]\n'
    '            if count:\n'
    '                raise ValueError("A parent account already exists")\n',
    '            self.conn.execute(\n'
    '                "INSERT INTO parent_users(email,salt,password_hash,created_at) VALUES(?,?,?,?)",\n'
    '                (email, salt.hex(), digest.hex(), now_ms()),\n'
    '            )\n'
    '            self.conn.commit()',
    '    def parent_login(self, email, password):',
    '            if path == "/admin/parents":',
]
for anchor in anchors:
    if source.count(anchor) != 1:
        raise SystemExit("Unexpected gateway source layout; no changes made.")

source = source.replace(
    '    FOREIGN KEY(parent_id) REFERENCES parent_users(id)\n);',
    '    FOREIGN KEY(parent_id) REFERENCES parent_users(id)\n);\n'
    'CREATE TABLE IF NOT EXISTS parent_signup_attempts (\n'
    '    ip TEXT NOT NULL,\n'
    '    attempted_at INTEGER NOT NULL\n'
    ');',
    1,
)

source = source.replace(
    '            count = self.conn.execute("SELECT COUNT(*) FROM parent_users").fetchone()[0]\n'
    '            if count:\n'
    '                raise ValueError("A parent account already exists")\n',
    '',
    1,
)

source = source.replace(
    '            self.conn.execute(\n'
    '                "INSERT INTO parent_users(email,salt,password_hash,created_at) VALUES(?,?,?,?)",\n'
    '                (email, salt.hex(), digest.hex(), now_ms()),\n'
    '            )\n'
    '            self.conn.commit()',
    '            try:\n'
    '                self.conn.execute(\n'
    '                    "INSERT INTO parent_users(email,salt,password_hash,created_at) VALUES(?,?,?,?)",\n'
    '                    (email, salt.hex(), digest.hex(), now_ms()),\n'
    '                )\n'
    '            except sqlite3.IntegrityError:\n'
    '                raise ValueError("An account with this email already exists")\n'
    '            self.conn.commit()',
    1,
)

signup_method = '''    # KIDS_ORBIT_MULTI_PARENT_V1
    def allow_parent_signup(self, ip):
        cutoff = now_ms() - 60 * 60 * 1000
        with self.lock:
            self.conn.execute(
                "DELETE FROM parent_signup_attempts WHERE attempted_at < ?", (cutoff,)
            )
            count = self.conn.execute(
                "SELECT COUNT(*) FROM parent_signup_attempts WHERE ip=? AND attempted_at>=?",
                (ip, cutoff),
            ).fetchone()[0]
            if count >= 5:
                self.conn.commit()
                return False
            self.conn.execute(
                "INSERT INTO parent_signup_attempts(ip,attempted_at) VALUES(?,?)",
                (ip, now_ms()),
            )
            self.conn.commit()
            return True

'''
source = source.replace(
    '    def parent_login(self, email, password):',
    signup_method + '    def parent_login(self, email, password):',
    1,
)

register_route = '''            if path == "/v1/parent/register":
                body = self.read_json()
                # Gateway is bound to localhost behind Caddy. Caddy appends the
                # actual peer address to X-Forwarded-For, so use the last entry.
                forwarded = self.headers.get("X-Forwarded-For", "")
                client_ip = forwarded.split(",")[-1].strip() or self.client_address[0]
                if not STORE.allow_parent_signup(client_ip):
                    return self.send_json(429, {"error": "signup_rate_limited"})
                try:
                    STORE.create_parent(body.get("email"), body.get("password"))
                except ValueError as exc:
                    return self.send_json(400, {"error": str(exc)})
                return self.send_json(201, {"ok": True})
'''
source = source.replace(
    '            if path == "/admin/parents":',
    register_route + '            if path == "/admin/parents":',
    1,
)

checks = [
    MARKER,
    "CREATE TABLE IF NOT EXISTS parent_signup_attempts",
    "def allow_parent_signup(self, ip):",
    'if path == "/v1/parent/register":',
    'return self.send_json(429, {"error": "signup_rate_limited"})',
    'An account with this email already exists',
    'forwarded.split(",")[-1].strip()',
]
missing = [item for item in checks if item not in source]
if missing:
    raise SystemExit("Post-patch validation failed; live gateway unchanged.")

try:
    compile(source, str(TARGET), "exec")
except SyntaxError as exc:
    raise SystemExit(f"Patched gateway syntax invalid; live gateway unchanged: {exc}")

if "--dry-run" in sys.argv:
    print("DRY RUN OK: multi-parent registration, rate limit and Python syntax validated.")
    print("Live gateway unchanged; no backup or restart performed.")
    raise SystemExit(0)

backup = TARGET.with_name(
    "gateway.py.pre-multi-parent-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
)
shutil.copy2(TARGET, backup)
TARGET.write_text(source)
print("Multi-parent registration patch applied.")
print("Backup created:", backup)
print("Next: run py_compile, then restart gateway and test /health.")
