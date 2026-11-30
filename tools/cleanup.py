#!/usr/bin/env python3
"""One-off cleanup: owners/supers must never carry a card QR token.

Run inside Google Cloud Shell (it already holds project credentials):
  curl -s "https://api.github.com/repos/Abanoub-Nassif/scouts-app/contents/tools/cleanup.py" \
    | python3 -c "import sys,json,base64;print(base64.b64decode(json.load(sys.stdin)['content']).decode())" | python3 -

Clears the `tok` field on every owner/super member document, deletes the matching
qr/<token> document, and removes the leftover probe auth user if it exists.
"""
import json, subprocess, urllib.request, urllib.error

PROJ = subprocess.check_output(["gcloud", "config", "get-value", "project"], text=True).strip()
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
ROOT = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
KEY = "AIzaSyDNSEom4RpU_pvW_Xw4E9qktCdtPG4PDIo"


def call(method, url, body=None, auth=True):
    data = json.dumps(body).encode() if body is not None else None
    headers = {"Content-Type": "application/json"}
    if auth:
        headers["Authorization"] = "Bearer " + TOKEN
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, url.split("/")[-1], e.read().decode()[:200])
        raise


print("project:", PROJ)
q = {"structuredQuery": {
    "from": [{"collectionId": "members"}],
    "where": {"fieldFilter": {"field": {"fieldPath": "r"},
                              "op": "in",
                              "value": {"arrayValue": {"values": [
                                  {"stringValue": "owner"}, {"stringValue": "super"}]}}}}}}
rows = call("POST", ROOT + ":runQuery", q)
cleared = 0
for row in rows:
    doc = row.get("document")
    if not doc:
        continue
    f = doc.get("fields", {})
    name = (f.get("n") or {}).get("stringValue", "?")
    role = (f.get("r") or {}).get("stringValue", "?")
    tok = (f.get("tok") or {}).get("stringValue")
    if not tok:
        print("no token:", name, role)
        continue
    call("PATCH", f"https://firestore.googleapis.com/v1/{doc['name']}?updateMask.fieldPaths=tok",
         {"fields": {"tok": {"nullValue": None}}})
    try:
        call("DELETE", ROOT + "/qr/" + tok)
    except urllib.error.HTTPError:
        pass
    cleared += 1
    print("cleared:", name, role, "token", tok[:6] + "...")
print("cleared total:", cleared)

try:
    look = call("POST", "https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + KEY,
                {"email": ["probe1@scouts.local"]})
    for u in look.get("users", []) or []:
        call("POST", "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=" + KEY,
             {"localId": u["localId"]})
        print("deleted probe auth user:", u.get("email"))
except urllib.error.HTTPError:
    print("probe lookup failed (fine if it never existed)")
print("done")
