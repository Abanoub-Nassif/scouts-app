#!/usr/bin/env python3
"""Delete Firebase Auth accounts by uid, with their Firestore docs (Cloud Shell).

  curl -sL https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/tools/delete-auth-user.py -o /tmp/d.py && python3 /tmp/d.py <uid> [<uid>...]

Safety rules:
  * a uid whose members/{uid} doc has role owner or super is REFUSED, always;
  * a uid with no members/{uid} doc is refused too (nothing to prove it is a
    throwaway account) unless you pass --force;
  * for every other uid the auth account, the members doc, the logins doc and
    every qr card doc that points at the uid are deleted.
Dry run by default: add --yes to actually delete.
"""
import json, subprocess, sys, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ}


def call(url, body=None, method=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method or ("POST" if data else "GET"), headers=HDRS)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode()[:200]}


def val(doc, field):
    f = (doc.get("fields") or {}).get(field) or {}
    for k in ("stringValue", "integerValue", "booleanValue"):
        if k in f:
            return f[k]
    return None


def run_query(collection, field, value):
    q = {"structuredQuery": {
        "from": [{"collectionId": collection}],
        "where": {"fieldFilter": {"field": {"fieldPath": field},
                                  "op": "EQUAL", "value": {"stringValue": value}}},
        "limit": 50}}
    code, res = call(BASE + ":runQuery", q)
    out = []
    if code == 200:
        for row in res if isinstance(res, list) else []:
            if isinstance(row, dict) and row.get("document"):
                out.append(row["document"])
    return out


def doc_name(doc):
    return doc.get("name", "").rsplit("/", 1)[-1]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    flags = {a for a in sys.argv[1:] if a.startswith("-")}
    go = "--yes" in flags
    force = "--force" in flags
    if not args:
        print(__doc__)
        return 1
    for uid in args:
        print(f"== {uid}")
        code, mem = call(f"{BASE}/members/{uid}")
        if code == 404:
            if not force:
                print("   REFUSED: no members doc, cannot prove this is a test account (use --force)")
                continue
            mem = {}
        elif code != 200:
            print("   REFUSED: cannot read members doc:", mem)
            continue
        role = (val(mem, "role") or val(mem, "r") or "member").lower()
        if role in ("owner", "super"):
            print(f"   REFUSED: role is {role} - never delete this account")
            continue
        name = val(mem, "n") or ""
        tok = val(mem, "tok") or ""

        logins = run_query("logins", "uid", uid)
        cards = run_query("qr", "uid", uid)
        if tok and not any(doc_name(c) == tok for c in cards):
            cards.append({"name": f"{BASE}/qr/{tok}"})

        print(f"   role={role} name={name!r} logins={len(logins)} cards={len(cards)}")
        for d in logins:
            print("   - logins/" + doc_name(d))
        for d in cards:
            print("   - qr/" + doc_name(d))
        print("   - members/" + uid)
        print("   - auth/" + uid)
        if not go:
            print("   dry run (add --yes to delete)")
            continue

        for d in logins + cards:
            c, r = call(d["name"], method="DELETE")
            print(f"   delete {d['name'].rsplit('/', 2)[-2]}/{doc_name(d)} -> {c}")
        c, r = call(f"{BASE}/members/{uid}", method="DELETE")
        print("   delete members ->", c)
        c, r = call(f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}/accounts:delete",
                    {"localId": uid})
        print("   delete auth ->", c if c == 200 else (c, r))
    return 0


if __name__ == "__main__":
    sys.exit(main())
