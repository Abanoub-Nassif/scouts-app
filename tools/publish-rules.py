#!/usr/bin/env python3
"""Publish firestore.rules to the scouts-marmina project.

Run from Cloud Shell (it already holds project credentials):

  curl -sL https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/tools/publish-rules.py -o /tmp/p.py && python3 /tmp/p.py

It reads the rules straight from the repo, creates a new ruleset, then points
the cloud.firestore release at it and prints the result.
"""
import json
import subprocess
import urllib.request

PROJ = "scouts-marmina"
RAW = "https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/firestore.rules"
API = f"https://firebaserules.googleapis.com/v1/projects/{PROJ}"


def call(url, body, method):
    req = urllib.request.Request(
        url, data=json.dumps(body).encode(), method=method,
        headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req))


tok = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
rules = urllib.request.urlopen(RAW).read().decode()
print("rules bytes:", len(rules), "qr list line:", "resource.data.uid == request.auth.uid" in rules)

rs = call(API + "/rulesets", {"source": {"files": [{"name": "firestore.rules", "content": rules}]}}, "POST")
name = rs["name"]
print("ruleset:", name)

rel = call(API + "/releases/cloud.firestore",
           {"release": {"name": f"projects/{PROJ}/releases/cloud.firestore", "rulesetName": name}}, "PATCH")
print("release now:", rel.get("rulesetName"))
print("OK" if rel.get("rulesetName") == name else "MISMATCH")
