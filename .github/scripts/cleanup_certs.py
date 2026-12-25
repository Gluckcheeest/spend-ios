"""Каждая сборка в CI создаёт новый сертификат разработчика («Created via API»): связка ключей
на раннере одноразовая, и прошлые сертификаты ей не достаются. У Apple лимит на их число —
когда он исчерпан, архив не подписывается.

Команда разработчика одна на несколько приложений (Embera, Life OS, приложение для путешествий),
и их сборки могут идти одновременно. Поэтому чистим осторожно:
  --older-than N   удалить одноразовые сертификаты старше N минут (чужая идущая сборка моложе);
  --serials A,B    удалить только сертификаты с этими серийными номерами (свой, из связки ключей раннера).
Сертификаты распространения и созданные вручную не трогаем никогда."""
import datetime as dt, json, os, sys, time, urllib.request, urllib.error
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

def arg(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv and sys.argv.index(name) + 1 < len(sys.argv) else None

older = arg("--older-than")
serials = {s.strip().upper().lstrip("0") for s in (arg("--serials") or "").split(",") if s.strip()}

certs = (call("GET", "/v1/certificates?limit=200&fields[certificates]=displayName,name,certificateType,expirationDate,serialNumber") or {}).get("data", [])
now = dt.datetime.now(dt.timezone.utc)
removed = 0
for c in certs:
    a = c["attributes"]
    if a.get("certificateType") not in ("DEVELOPMENT", "IOS_DEVELOPMENT"): continue
    if (a.get("displayName") or a.get("name") or "") != "Created via API": continue
    if serials:
        if (a.get("serialNumber") or "").upper().lstrip("0") not in serials: continue
    elif older:
        exp = a.get("expirationDate")
        if not exp: continue
        # Сертификат разработчика живёт год: дата выпуска = срок минус год.
        created = dt.datetime.fromisoformat(exp.replace("Z", "+00:00")) - dt.timedelta(days=365)
        if now - created < dt.timedelta(minutes=int(older)): continue
    else:
        continue
    if call("DELETE", f"/v1/certificates/{c['id']}") is not None:
        print("revoked", c["id"]); removed += 1
print(f"CI dev certificates removed: {removed}")
