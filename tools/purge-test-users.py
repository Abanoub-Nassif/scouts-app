#!/usr/bin/env python3
"""Delete the leftover test Firebase Auth users (test members + the probe user).

Run it from a checkout of this repo, in a shell that already holds project
credentials (Google Cloud Shell is the easy one):

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  python3 tools/purge-test-users.py

Only these addresses are touched. A user with no member document cannot log in
to the app anyway, but leaving real auth accounts behind is still wrong.
"""
import json, subprocess, urllib.request, urllib.error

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


deleted = 0
for email in EMAILS:
    look = call(IT + "/accounts:lookup", {"email": [email]})
    users = look.get("users") or []
    if not users:
        print("absent:", email)
        continue
    for u in users:
        call(IT + "/accounts:delete", {"localId": u["localId"]})
        deleted += 1
        print("deleted:", email, u["localId"])
print("deleted total:", deleted)
