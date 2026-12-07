#!/usr/bin/env python3
"""Create the first Kids Orbit parent account without displaying secrets."""
import getpass
import json
import sys
import urllib.error
import urllib.request

url = "http://127.0.0.1:8787/admin/parents"
email = input("Parent email: ").strip()
password = getpass.getpass("Create parent password (12+ characters): ")
confirm = getpass.getpass("Confirm parent password: ")
if password != confirm:
    raise SystemExit("Passwords do not match.")
if len(password) < 12:
    raise SystemExit("Password must be at least 12 characters.")
admin_key = getpass.getpass("Gateway admin key (hidden input): ")
body = json.dumps({"email": email, "password": password}).encode("utf-8")
request = urllib.request.Request(
    url, data=body, method="POST",
    headers={
        "Content-Type": "application/json",
        "X-Admin-Key": admin_key,
    },
)
try:
    with urllib.request.urlopen(request, timeout=15) as response:
        print("Parent account created." if response.status == 201 else "Unexpected response.")
except urllib.error.HTTPError as exc:
    try:
        result = json.loads(exc.read().decode("utf-8"))
        print("Account creation failed:", result.get("error", "HTTP error"))
    except Exception:
        print("Account creation failed with HTTP", exc.code)
except Exception:
    print("Could not reach the local gateway. Check that kidorbit-gateway is running.")
finally:
    password = ""
    confirm = ""
    admin_key = ""
