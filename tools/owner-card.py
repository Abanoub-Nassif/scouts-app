#!/usr/bin/env python3
"""Create (or repair) the owner account's login card for Abanoub.

Run in Google Cloud Shell:
  curl -s "https://api.github.com/repos/Abanoub-Nassif/scouts-app/contents/tools/owner-card.py" \
    | jq -r .content | base64 -d > /tmp/owner.py && python3 /tmp/owner.py

- reuses the existing owner member document
- makes sure it has an 8-digit password and a logins/<sha256(name)> document
- mints a fresh 24-char card token and stores it ONLY in qr/<token> (unguessable id),
  never on the member document, so stage admins cannot list it
"""
import hashlib, json, os, random, subprocess, urllib.request, urllib.error

PROJ = "scouts-marmina"
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
ROOT = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"


def call(method, url, body=None, auth=True):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Content-Type": "application/json", "X-Goog-User-Project": PROJ}
    if auth:
        h["Authorization"] = "Bearer " + TOKEN
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, url.split("/")[-1], e.read().decode()[:300])
        raise


def sv(v):
    return {"stringValue": str(v)}


def name_key(n):
    return " ".join(str(n or "").split())


q = {"structuredQuery": {"from": [{"collectionId": "members"}],
                         "where": {"fieldFilter": {"field": {"fieldPath": "r"}, "op": "EQUAL",
                                                   "value": {"stringValue": "owner"}}}}}
rows = call("POST", ROOT + ":runQuery", q)
docs = [r["document"] for r in rows if r.get("document")]
if not docs:
    raise SystemExit("no owner member document found")
doc = docs[0]
f = doc.get("fields", {})
name = (f.get("n") or {}).get("stringValue", "")
email = (f.get("e") or {}).get("stringValue", "")
pin = (f.get("pin") or {}).get("stringValue", "")
uid = doc["name"].rsplit("/", 1)[-1]
print("owner:", name, uid, email)

if not email:
    raise SystemExit("owner document has no email field")

if not pin or len(pin) < 6:
    pin = os.environ.get("OWNER_PIN") or "".join(str(random.randrange(10)) for _ in range(8))
    try:
        call("POST", IT + "/accounts:update", {"localId": uid, "password": pin})
    except urllib.error.HTTPError:
        print("warning: auth password not set (identitytoolkit refused); using the pin already stored")
    call("PATCH", f"https://firestore.googleapis.com/v1/{doc['name']}?updateMask.fieldPaths=pin",
         {"fields": {"pin": sv(pin)}})
    print("password reset")

key = hashlib.sha256(name_key(name).encode("utf-8")).hexdigest()
call("PATCH", ROOT + "/logins/" + key, {"fields": {"n": sv(name), "e": sv(email)}})

alphabet = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"
tok = "".join(random.choice(alphabet) for _ in range(24))
call("PATCH", ROOT + "/qr/" + tok, {"fields": {"e": sv(email), "uid": sv(uid), "p": sv(pin)}})

# make sure no token is left on the member document
call("PATCH", f"https://firestore.googleapis.com/v1/{doc['name']}?updateMask.fieldPaths=tok",
     {"fields": {"tok": {"nullValue": None}}})

print(json.dumps({"name": name, "password": pin, "token": tok, "uid": uid,
                  "email": email, "login_doc": key}, ensure_ascii=False))
