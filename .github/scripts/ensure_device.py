"""Xcode signs an archive for development first, and Apple refuses a development
profile while the team has no registered devices. A new account with no Mac never
registers one, so register a placeholder iPhone once (only when the list is empty)."""
import json, os, secrets, sys, time, urllib.request
import jwt  # pyjwt

key_id, issuer, path = os.environ["KEY_ID"], os.environ["ISSUER"], os.environ["KEY_PATH"]
token = jwt.encode({"iss": issuer, "iat": int(time.time()), "exp": int(time.time()) + 600, "aud": "appstoreconnect-v1"},
                   open(path).read(), algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})

def call(method, url, body=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + url, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r: return json.load(r)
    except urllib.error.HTTPError as e:
        print(f"::error::App Store Connect API {method} {url}: {e.code} {e.read().decode()[:500]}"); sys.exit(1)

devices = call("GET", "/v1/devices?limit=200")["data"]
ios = [d for d in devices if d["attributes"]["platform"] == "IOS" and d["attributes"]["status"] == "ENABLED"]
if ios:
    print(f"Devices on the team: {len(ios)}, nothing to add"); sys.exit(0)
udid = "00008110-" + secrets.token_hex(8).upper()
call("POST", "/v1/devices", {"data": {"type": "devices", "attributes": {"name": "CI placeholder", "platform": "IOS", "udid": udid}}})
print("Registered a placeholder device so Xcode can create signing profiles")
