#!/usr/bin/env python3
"""Repair members whose card document is missing, with admin credentials.

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  python3 tools/repair-cards.py                 # dry run: who is broken, what would happen
  python3 tools/repair-cards.py --uid <uid>     # dry run for one member
  python3 tools/repair-cards.py --yes           # actually repair every broken member

A member's card token lives on members/{uid}.tok; the credentials behind it
live in qr/{token}. When that document is gone, the card prints and looks
right but signing in with it fails, and the dashboard's "إصدار كارت جديد"
cannot help either: the password went with the document, and a browser cannot
set another account's password. The dashboard now says so and points the member
at the big admin. This script does it with admin credentials:
it mints a fresh 24-char token, sets a new 12-digit password on the auth
account, writes qr/<token> = {e, uid, p} and points members/{uid}.tok at it.

Prints the new password and token for each repaired member so they can be
handed over (the card itself carries the token, not the password).
Dry run unless --yes is passed.
"""
import json, secrets, subprocess, sys, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ}
ALPHABET = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def call(url, body=None, method=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method or ("POST" if data else "GET"), headers=HDRS)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode()[:200]}


def listing(collection):
    out, token = {}, None
    while True:
        url = f"{BASE}/{collection}?pageSize=300" + ("&pageToken=" + token if token else "")
        code, page = call(url)
        if code != 200:
            sys.exit(f"cannot list {collection}: {page}")
        for doc in page.get("documents", []):
            out[doc["name"].rsplit("/", 1)[-1]] = doc.get("fields") or {}
        token = page.get("nextPageToken")
        if not token:
            return out


def val(fields, name):
    f = fields.get(name) or {}
    for k in ("stringValue", "integerValue", "booleanValue"):
        if k in f:
            return f[k]
    return ""


def main():
    args = sys.argv[1:]
    go = "--yes" in args
    uid_filter = ""
    if "--uid" in args:
        uid_filter = args[args.index("--uid") + 1]

    members = listing("members")
    cards = listing("qr")

    broken = []
    for uid, m in members.items():
        tok = val(m, "tok")
        if uid_filter and uid != uid_filter:
            continue
        if not tok:
            print(f"skip {uid}: no card token at all (this member needs a card from the big admin)")
        elif tok not in cards:
            broken.append((uid, m, tok))

    if not broken:
        print("nothing broken: every member with a card token has its card document")
        return

    print(f"{len(broken)} broken card(s):")
    for uid, m, tok in broken:
        print(f"  {val(m,'code') or '—':8} {val(m,'r') or 'member':7} {val(m,'n')[:28]:28} uid {uid}")
    if not go:
        print("\ndry run. add --yes to mint a new card and password for each of them.")
        return

    for uid, m, old in broken:
        email = val(m, "e")
        if not email:
            print(f"  {uid}: no email on the member document, skipped")
            continue
        pin = "".join(secrets.choice("0123456789") for _ in range(12))
        code, res = call(IT + "/accounts:update", {"localId": uid, "password": pin})
        if code != 200:
            print(f"  {uid}: password change failed {res}")
            continue
        nt = "".join(secrets.choice(ALPHABET) for _ in range(24))
        code, res = call(f"{BASE}/qr/{nt}", {"fields": {"e": {"stringValue": email},
                                                         "uid": {"stringValue": uid},
                                                         "p": {"stringValue": pin}}},
                         method="PATCH")
        if code != 200:
            print(f"  {uid}: card write failed {res}")
            continue
        code, res = call(f"{BASE}/members/{uid}?updateMask.fieldPaths=tok",
                         {"fields": {"tok": {"stringValue": nt}}}, method="PATCH")
        if code != 200:
            print(f"  {uid}: member token update failed {res} (card {nt} exists but is not linked)")
            continue
        print(json.dumps({"uid": uid, "name": val(m, "n"), "code": val(m, "code"),
                          "token": nt, "password": pin}, ensure_ascii=False))


if __name__ == "__main__":
    main()
