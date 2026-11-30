#!/usr/bin/env python3
"""Delete the leftover test Firebase Auth users (test members + the probe user).

Run it from a checkout of this repo, in a shell that already holds project
credentials (Google Cloud Shell is the easy one):

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  python3 tools/purge-test-users.py

Only these addresses are touched. A user with no member document cannot log in
to the app anyway, but leaving real auth accounts behind is still wrong.
"""
import hashlib, json, subprocess, urllib.request, urllib.error

PROJ = "scouts-marmina"
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"

EMAILS = [
    "u9429783781@scouts.local",   # بيتر سمير
    "u5008067265@scouts.local",   # كيرلس عاطف
    "u1240256818@scouts.local",   # مارك مجدي
    "u4788820013@scouts.local",   # مينا جرجس
    "probe1@scouts.local",        # the leftover probe account
]


def call(url, body):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST",
                                 headers={"Authorization": "Bearer " + TOKEN,
                                          "Content-Type": "application/json",
                                          "X-Goog-User-Project": PROJ})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, url.rsplit(":", 1)[-1], e.read().decode()[:200])
        return {}


FS = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
HDR = {"Authorization": "Bearer " + TOKEN, "X-Goog-User-Project": PROJ}


def fs_get(path):
    req = urllib.request.Request(f"{FS}/{path}", headers=HDR)
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read().decode())
    except urllib.error.HTTPError:
        return None


def fs_del(path):
    req = urllib.request.Request(f"{FS}/{path}", method="DELETE", headers=HDR)
    try:
        with urllib.request.urlopen(req):
            print("  doc deleted:", path)
            return True
    except urllib.error.HTTPError as e:
        print("  HTTP", e.code, path, e.read().decode()[:160])
        return False


def login_doc_id(name):
    """Same id the app uses: sha256 hex of the trimmed, space-collapsed name."""
    norm = " ".join(str(name or "").split())
    return hashlib.sha256(norm.encode("utf-8")).hexdigest()


deleted = 0
uids = []
for email in EMAILS:
    look = call(IT + "/accounts:lookup", {"email": [email]})
    users = look.get("users") or []
    if not users:
        print("absent:", email)
        continue
    for u in users:
        call(IT + "/accounts:delete", {"localId": u["localId"]})
        deleted += 1
        uids.append(u["localId"])
        print("deleted:", email, u["localId"])
print("deleted total:", deleted)

# every trace of those accounts in Firestore: member doc, its card token doc,
# and the name -> email login mapping
for uid in uids:
    m = fs_get(f"members/{uid}")
    name = ""
    if m and m.get("fields"):
        f = m["fields"]
        name = (f.get("n") or {}).get("stringValue", "")
        tok = (f.get("tok") or {}).get("stringValue", "")
        fs_del(f"members/{uid}")
        if tok:
            fs_del(f"qr/{tok}")
    if name:
        fs_del("logins/" + login_doc_id(name))
print("done")
