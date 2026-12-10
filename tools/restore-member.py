#!/usr/bin/env python3
"""Undo a member delete: put the member back, with a fresh password and card.

Every member delete leaves a copy in the `trash` collection first (without the
password). Run this from a checkout of this repo, in a shell that already holds
project credentials (Google Cloud Shell is the easy one):

  python3 tools/restore-member.py                 # list the trash
  python3 tools/restore-member.py <trash-doc-id>  # show what would be restored
  python3 tools/restore-member.py <trash-doc-id> --yes

Dry run by default. A copy is only restored when it really is a member
(members.r == 'member'), the auth account still exists, and the document ids
look like what the app writes. An existing members/<uid> is never overwritten.
The restore mints a new password and a new card, and prints the password once.
"""
import json, random, re, secrets, subprocess, sys, time, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ}
ALPHA = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def call(url, body=None, method=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method or ("POST" if data else "GET"), headers=HDRS)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode()[:300]}


def simple(doc, field):
    f = (doc.get("fields") or {}).get(field) or {}
    for k in ("stringValue", "integerValue", "booleanValue"):
        if k in f:
            return f[k]
    return None


def fields_of(doc, field):
    f = (doc.get("fields") or {}).get(field) or {}
    return f.get("mapValue", {}).get("fields") or {}


def all_trash():
    out, token = [], None
    while True:
        url = BASE + "/trash?pageSize=100" + (f"&pageToken={token}" if token else "")
        code, res = call(url)
        if code != 200:
            print("cannot read trash:", res)
            return out
        out += res.get("documents", [])
        token = res.get("nextPageToken")
        if not token:
            return out


def auth_user(uid):
    code, res = call(IT + "/accounts:lookup", {"localId": [uid]})
    if code != 200:
        return None, f"cannot read the auth account: {res}"
    users = res.get("users") or []
    return (users[0] if users else None), None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    go = "--yes" in sys.argv[1:]
    if not args:
        docs = all_trash()
        if not docs:
            print("trash is empty")
            return 0
        print(f"{len(docs)} deleted member(s) in trash:")
        for d in docs:
            did = d["name"].rsplit("/", 1)[-1]
            uid = simple(d, "uid")
            c, _ = call(f"{BASE}/members/{uid}")
            when = time.strftime("%Y-%m-%d %H:%M", time.gmtime((simple(d, "ts") or 0) / 1000))
            print(f"  {did}  {simple(d, 'n')}  stage={simple(d, 'stage')}  {when}  by={simple(d, 'by')}"
                  + ("   (العضو لسه موجود - الحذف مكملش)" if c == 200 else ""))
        print("\nrun again with one id to see what it restores")
        return 0

    tid = args[0]
    code, doc = call(f"{BASE}/trash/{tid}")
    if code != 200:
        print("cannot read trash doc:", doc)
        return 1
    uid, lk, qk = simple(doc, "uid"), simple(doc, "loginId"), simple(doc, "qrId")
    mfields, lfields = fields_of(doc, "members"), fields_of(doc, "logins")
    role = (mfields.get("r") or {}).get("stringValue")
    print(f"member : {simple(doc, 'n')}  uid={uid}  role={role}  stage={simple(doc, 'stage')}")
    print(f"deleted: {time.strftime('%Y-%m-%d %H:%M', time.gmtime((simple(doc, 'ts') or 0) / 1000))} by {simple(doc, 'by')}")

    if role != "member":
        print("REFUSED: this copy is not a plain member; a restore only puts members back")
        return 1
    if not re.fullmatch(r"[A-Za-z0-9]{20,40}", uid or ""):
        print("REFUSED: uid does not look like an auth uid")
        return 1
    if lk and not re.fullmatch(r"[0-9a-f]{64}", lk):
        print("REFUSED: loginId is not a name hash")
        return 1
    if qk and not re.fullmatch(r"[A-Za-z0-9]{24,26}", qk):
        print("REFUSED: qrId is not a card token")
        return 1

    c, _ = call(f"{BASE}/members/{uid}")
    if c == 200:
        print("nothing to do: the member is back already")
        return 0
    if lk:
        c, other = call(f"{BASE}/logins/{lk}")
        if c == 200 and simple(other, "uid") != uid:
            print("REFUSED: that name now has a login document for another account")
            return 1
    user, err = auth_user(uid)
    if err:
        print("REFUSED:", err)
        return 1
    if not user:
        print("REFUSED: the auth account is gone, so a restored member could not sign in")
        return 1
    print(f"account: {user.get('email', '?')} (still in Auth)")

    new_pass = "".join(secrets.choice("0123456789") for _ in range(12))
    new_tok = "".join(secrets.choice(ALPHA) for _ in range(24))
    if not go:
        print("would set a new password on the account, write members + logins + qr, and print the password")
        print("dry run: nothing written. add --yes to restore")
        return 0

    code, res = call(IT + "/accounts:update", {"localId": uid, "password": new_pass})
    if code != 200:
        print("FAILED: could not set a new password:", res)
        return 1
    mfields["tok"] = {"stringValue": new_tok}
    plan = [("members", uid, mfields),
            ("logins", lk, lfields),
            ("qr", new_tok, {"e": {"stringValue": (lfields.get("e") or {}).get("stringValue", "")},
                             "uid": {"stringValue": uid}, "p": {"stringValue": new_pass}})]
    for coll, did, fields in plan:
        if not did or not fields:
            print(f"  skip {coll}: nothing to write")
            continue
        c, res = call(f"{BASE}/{coll}/{did}", {"fields": fields}, "PATCH")
        print(f"  wrote {coll}/{did}" if c == 200 else f"  FAILED {coll}/{did}: {res}")
    print(f"\nrestored. new password: {new_pass}")
    print("(shown once: the card is qr/" + new_tok + ")")
    return 0


if __name__ == "__main__":
    sys.exit(main())
