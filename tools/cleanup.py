#!/usr/bin/env python3
"""One-off cleanup: owners/supers must never carry a credential on their member
document, because stage admins can list members.

Run it from a checkout of this repo, in a shell that already holds project
credentials (Google Cloud Shell is the easy one):

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  python3 tools/cleanup.py

Clears the `tok` and `pin` fields on every owner/super member document, deletes
the matching qr/<token> document, and removes the leftover probe auth user if it
exists. Rotate the owner password afterwards: a `pin` that was readable there
must be treated as exposed.
"""
import json, subprocess, urllib.request, urllib.error

PROJ = subprocess.check_output(["gcloud", "config", "get-value", "project"], text=True).strip()
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
ROOT = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"


def call(method, url, body=None, auth=True):
    data = json.dumps(body).encode() if body is not None else None
    headers = {"Content-Type": "application/json", "X-Goog-User-Project": PROJ}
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
    pin = (f.get("pin") or {}).get("stringValue")
    if not tok and not pin:
        print("clean:", name, role)
        continue
    if pin:
        call("PATCH", f"https://firestore.googleapis.com/v1/{doc['name']}?updateMask.fieldPaths=pin",
             {"fields": {"pin": {"nullValue": None}}})
        print("cleared pin:", name, role)
    if not tok:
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
    look = call("POST", "https://identitytoolkit.googleapis.com/v1/projects/" + PROJ + "/accounts:lookup",
                {"email": ["probe1@scouts.local"]})
    for u in look.get("users", []) or []:
        call("POST", "https://identitytoolkit.googleapis.com/v1/projects/" + PROJ + "/accounts:delete",
             {"localId": u["localId"]})
        print("deleted probe auth user:", u.get("email"))
except urllib.error.HTTPError:
    print("probe lookup failed (fine if it never existed)")
print("done")
