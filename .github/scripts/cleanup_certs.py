"""Каждая сборка в CI создаёт новый сертификат разработчика («Created via API»): связка ключей
на раннере одноразовая, и прошлые сертификаты ей не достаются. У Apple лимит на их число —
когда он исчерпан, архив не подписывается. Удаляем только такие одноразовые сертификаты
разработчика; сертификаты распространения и созданные вручную не трогаем."""
import json, os, sys, time, urllib.request, urllib.error
import jwt  # pyjwt

key_id, issuer, path = os.environ["KEY_ID"], os.environ["ISSUER"], os.environ["KEY_PATH"]
token = jwt.encode({"iss": issuer, "iat": int(time.time()), "exp": int(time.time()) + 600, "aud": "appstoreconnect-v1"},
                   open(path).read(), algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})

def call(method, url):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + url, method=method,
                                 headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req) as r:
            body = r.read()
            return json.loads(body) if body else {}
    except urllib.error.HTTPError as e:
        print(f"::warning::App Store Connect API {method} {url}: {e.code} {e.read().decode()[:300]}"); return None

certs = (call("GET", "/v1/certificates?limit=200&fields[certificates]=displayName,name,certificateType") or {}).get("data", [])
dev = [c for c in certs
       if c["attributes"].get("certificateType") in ("DEVELOPMENT", "IOS_DEVELOPMENT")
       and (c["attributes"].get("displayName") or c["attributes"].get("name") or "") == "Created via API"]
for c in dev:
    if call("DELETE", f"/v1/certificates/{c['id']}") is not None:
        print("revoked", c["id"])
print(f"CI dev certificates removed: {len(dev)}")
