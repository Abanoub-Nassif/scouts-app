#!/usr/bin/env python3
"""Delete Firebase Auth accounts by uid (Cloud Shell).

  curl -sL https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/tools/delete-auth-user.py -o /tmp/d.py && python3 /tmp/d.py <uid> [<uid>...]
"""
import json, subprocess, sys, urllib.request, urllib.error

PROJ = "scouts-marmina"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
URL = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}/accounts:delete"

for uid in sys.argv[1:]:
    body = json.dumps({"localId": uid}).encode()
    req = urllib.request.Request(URL, data=body, method="POST", headers={
        "Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ})
    try:
        urllib.request.urlopen(req)
        print("deleted:", uid)
    except urllib.error.HTTPError as e:
        print("HTTP", e.code, uid, e.read().decode()[:160])
