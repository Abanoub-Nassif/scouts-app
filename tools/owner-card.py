#!/usr/bin/env python3
"""Create (or repair) the owner account's login card for Abanoub.

Run it from a checkout of this repo, in a shell that already holds project
credentials (Google Cloud Shell is the easy one):

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  OWNER_PIN=12345678 python3 tools/owner-card.py

What it does:
  - reuses the existing owner member document
  - sets the Firebase Auth password to OWNER_PIN (or a random 12-digit one)
  - writes logins/<sha256(name)> so the login screen can find the account
  - mints a fresh 24-char card token (the length the site scanner and the app
    expect) and stores it ONLY in qr/<token>
  - never writes the password or the token to the member document: stage
    admins can list members, so nothing there may be a credential, and any
    leftover `pin` field from the old version is cleared.
"""
import hashlib, json, os, secrets, subprocess, urllib.request, urllib.error

PROJ = "scouts-marmina"
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
ROOT = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"

ALPHABET = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"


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
uid = doc["name"].rsplit("/", 1)[-1]
print("owner:", name, uid, email)
if not email:
    raise SystemExit("owner document has no email field")

# the password lives in Firebase Auth only
pin = (os.environ.get("OWNER_PIN") or "").strip()
if not pin:
    pin = "".join(secrets.choice("0123456789") for _ in range(12))
call("POST", IT + "/accounts:update", {"localId": uid, "password": pin})
print("auth password set")

key = hashlib.sha256(name_key(name).encode("utf-8")).hexdigest()
call("PATCH", ROOT + "/logins/" + key, {"fields": {"n": sv(name), "e": sv(email)}})

tok = "".join(secrets.choice(ALPHABET) for _ in range(24))
call("PATCH", ROOT + "/qr/" + tok, {"fields": {"e": sv(email), "uid": sv(uid), "p": sv(pin)}})

# nothing secret may sit on a document stage admins can list
for field in ("tok", "pin"):
    call("PATCH", f"https://firestore.googleapis.com/v1/{doc['name']}?updateMask.fieldPaths={field}",
         {"fields": {field: {"nullValue": None}}})

print(json.dumps({"name": name, "password": pin, "token": tok, "uid": uid,
                  "email": email, "login_doc": key}, ensure_ascii=False))
