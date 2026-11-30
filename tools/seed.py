#!/usr/bin/env python3
"""Seed the scouts project with test accounts (owner, stage admins, members).

Run inside Google Cloud Shell, which already holds project credentials:
  curl -sL https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/tools/seed.py | python3 -

Writes through the admin APIs, so Firestore rules are bypassed on purpose.
Passwords are random and only printed here; nothing is written to the repo.
"""
import json, random, subprocess, sys, time, urllib.request, urllib.error, hashlib

PROJ = subprocess.check_output(["gcloud", "config", "get-value", "project"], text=True).strip()
TOKEN = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
FS = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"
KEY = "AIzaSyDNSEom4RpU_pvW_Xw4E9qktCdtPG4PDIo"  # public web API key, already in cloud.js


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
        print("HTTP", e.code, url.split("/")[-1], e.read().decode()[:300])
        raise


def pw():
    return "".join(str(random.randrange(10)) for _ in range(8))


def tok():
    a = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    return "".join(random.choice(a) for _ in range(24))


def sv(v):
    return {"stringValue": str(v)}


def iv(v):
    return {"integerValue": str(int(v))}


def make_user(name, role, stage, gender, num):
    password = pw()
    email = "u%d@scouts.local" % random.randrange(10**9, 10**10)
    acc = call("POST", "https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + KEY,
               {"email": email, "password": password, "returnSecureToken": True}, auth=False)
    uid = acc["localId"]
    code = "SC-" + uid[-6:].upper()
    card = tok()
    member = {
        "n": sv(name), "s": sv(stage), "g": sv(gender), "r": sv(role),
        "e": sv(email), "code": sv(code), "codeNum": iv(num),
        "ts": iv(int(time.time()*1000)), "tok": sv(card),
    }
    call("PATCH", FS + "/members/" + uid, {"fields": member})
    key = hashlib.sha256(name.strip().encode("utf-8")).hexdigest()
    call("PATCH", FS + "/logins/" + key, {"fields": {"e": sv(email), "uid": sv(uid)}})
    if role == "member":
        # only members get a card; an owner or super admin signs in by name, so
        # no stage admin can ever read their password through the card doc
        call("PATCH", FS + "/qr/" + card, {"fields": {"e": sv(email), "uid": sv(uid), "p": sv(password)}})
    else:
        call("PATCH", FS + "/members/" + uid, {"fields": {k: v for k, v in member.items() if k != "tok"}})
    return {"name": name, "role": role, "stage": stage, "email": email,
            "password": password, "card": card, "code": code}


PEOPLE = [
    ("أبانوب نصيف", "owner", "all", "m"),
    ("مينا جرجس", "stage", "k", "m"),
    ("بيتر سمير", "member", "a", "m"),
    ("مارك مجدي", "member", "k", "m"),
    ("كيرلس عاطف", "member", "m", "m"),
]

out = []
for i,(name, role, stage, gender) in enumerate(PEOPLE, start=1):
    out.append(make_user(name, role, stage, gender, i))
    print("done:", name, role, stage)

print("\n===== TEST CREDENTIALS =====")
for r in out:
    print("%-14s %-7s %-4s pass=%s  card=%s" % (r["name"], r["role"], r["stage"], r["password"], r["card"]))
print("===== END =====")
