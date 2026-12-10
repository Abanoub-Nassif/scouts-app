#!/usr/bin/env python3
"""Set a new password for a member or an admin, and print it once.

An admin's card carries identity, not a credential, so there is nothing on the
card to fall back on: this is how an admin gets a password again. Run it from a
checkout of this repo, in a shell that already holds project credentials
(Google Cloud Shell is the easy one):

  python3 tools/reset-password.py "كيرلس اسحاق"          # dry run
  python3 tools/reset-password.py "كيرلس اسحاق" --yes
  python3 tools/reset-password.py <uid> --yes

The name is the one on the member document (the login document is keyed by its
hash). Nothing is written without --yes.
"""
import hashlib, json, re, secrets, subprocess, sys, urllib.parse, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ}


def call(url, body=None, method=None):
    data = json.dumps(body).encode() if body is not None else None
    m = method or ("POST" if data else "GET")
    req = urllib.request.Request(url, data=data, method=m, headers=HDRS)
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


def find(what):
    what = what.strip()
    if re.fullmatch(r"[A-Za-z0-9]{20,40}", what):
        c, doc = call(f"{BASE}/members/{what}")
        return (what, doc) if c == 200 else (None, doc)
    key = hashlib.sha256(re.sub(r"\s+", " ", what).encode("utf-8")).hexdigest()
    c, login = call(f"{BASE}/logins/{key}")
    if c != 200:
        return None, "no login document for that name"
    uid = simple(login, "uid")
    if not uid:
        return None, "the login document has no uid (older record): pass the uid instead"
    c, doc = call(f"{BASE}/members/{uid}")
    return (uid, doc) if c == 200 else (None, doc)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    go = "--yes" in sys.argv[1:]
    if not args:
        print(__doc__)
        return 1
    uid, doc = find(" ".join(args))
    if not uid:
        print("REFUSED:", doc if isinstance(doc, str) else doc)
        return 1
    name, role, stage = simple(doc, "n"), simple(doc, "r") or "member", simple(doc, "s")
    print(f"member: {name}  role={role}  stage={stage}  uid={uid}")
    c, res = call(IT + "/accounts:lookup", {"localId": [uid]})
    users = (res.get("users") or []) if c == 200 else []
    if not users:
        print("REFUSED: no auth account for that uid, so a new password would do nothing")
        return 1
    print(f"account: {users[0].get('email', '?')}")
    pw = "".join(secrets.choice("0123456789") for _ in range(12))
    if not go:
        print("would set a new password on this account (dry run: nothing written)")
        return 0
    c, res = call(IT + "/accounts:update", {"localId": uid, "password": pw})
    if c != 200:
        print("FAILED:", res)
        return 1
    # a member's card carries the password, so the account password and the card
    # must move together or the card stops working.
    tok = simple(doc, "tok")
    if tok:
        email = users[0].get("email") or ""
        q = (f"{BASE}/qr/{urllib.parse.quote(tok)}"
             "?updateMask.fieldPaths=e&updateMask.fieldPaths=uid&updateMask.fieldPaths=p")
        c, res = call(q, {"fields": {"e": {"stringValue": email},
                                     "uid": {"stringValue": uid},
                                     "p": {"stringValue": pw}}}, method="PATCH")
        if c != 200:
            print(f"\nnew password for {name}: {pw}")
            print("WARNING: the account has the new password but the card was NOT updated, so the card")
            print("         will not log in until it is reissued. Reason:", res)
            return 1
        print("card updated with the same password")
    print(f"\nnew password for {name}: {pw}")
    print("(shown once. If the member has a card it was updated to the same password, so the card and")
    print(" the typed password both work. An admin has no card: sign in with the name and this password.)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
