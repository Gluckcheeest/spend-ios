"""Read-only: what App Store Connect knows about our uploads and builds."""
import json, os, sys, time, urllib.request, urllib.error
import jwt

key_id, issuer, path = os.environ["KEY_ID"], os.environ["ISSUER"], os.environ["KEY_PATH"]
token = jwt.encode({"iss": issuer, "iat": int(time.time()), "exp": int(time.time()) + 600, "aud": "appstoreconnect-v1"},
                   open(path).read(), algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})

def get(url):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + url, headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req) as r: return json.load(r)
    except urllib.error.HTTPError as e:
        print(f"{url}: HTTP {e.code} {e.read().decode()[:800]}"); return None

apps = get("/v1/apps?filter[bundleId]=com.gluckcheeest.spend") or {"data": []}
for a in apps["data"]:
    aid = a["id"]; print("App", aid, a["attributes"]["name"])
    b = get(f"/v1/builds?filter[app]={aid}&sort=-uploadedDate&limit=10")
    for x in (b or {}).get("data", []):
        at = x["attributes"]; print("BUILD", at.get("version"), at.get("processingState"), at.get("uploadedDate"), "expired" if at.get("expired") else "")
    u = get(f"/v1/apps/{aid}/buildUploads?limit=10")
    for x in (u or {}).get("data", []):
        print("UPLOAD", json.dumps(x["attributes"], ensure_ascii=False)[:1500])

# Сертификаты: Apple разрешает ограниченное число, CI создаёт по одному на сборку.
c = get("/v1/certificates?limit=200&fields[certificates]=name,displayName,certificateType,expirationDate,platform")
for x in (c or {}).get("data", []):
    at = x["attributes"]
    print("CERT", x["id"], at.get("certificateType"), at.get("displayName") or at.get("name"), at.get("expirationDate"))

# --wait: poll the newest upload until Apple finishes with it, fail with Apple's errors.
if "--wait" in sys.argv and apps["data"]:
    aid = apps["data"][0]["id"]; want = os.environ.get("BUILD_NUMBER")
    for _ in range(40):
        u = get(f"/v1/apps/{aid}/buildUploads?limit=10") or {"data": []}
        mine = [x for x in u["data"] if not want or x["attributes"].get("cfBundleVersion") == want]
        if mine:
            st = mine[0]["attributes"]["state"]
            print("state:", st.get("state"))
            if st.get("state") == "FAILED":
                for e in st.get("errors", []): print(f"::error::Apple отклонил сборку: {e.get('code')} {e.get('description')}")
                sys.exit(1)
            if st.get("state") == "COMPLETE":
                print("Сборка обработана Apple и видна в TestFlight"); sys.exit(0)
        time.sleep(30)
    print("::warning::Apple ещё обрабатывает сборку — проверьте TestFlight позже")
