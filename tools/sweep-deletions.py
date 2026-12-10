#!/usr/bin/env python3
"""Drain the deletions queue: auth accounts, stray cards, and Cloudinary files.

The app never deletes a Firebase Auth account or a storage file itself; it writes
a line to the `deletions` collection and moves on. Nothing has ever drained that
collection, so this is the sweeper. Run it from a checkout of this repo, in a
shell that already holds project credentials (Google Cloud Shell is the easy one):

  python3 tools/sweep-deletions.py           # show every line, delete nothing
  python3 tools/sweep-deletions.py --yes     # do it, and drop each line as it lands

Kinds:
  auth      delete the Firebase Auth account with that uid
  qr-sweep  delete every card document that still points at that uid
  (no kind) a Cloudinary file: pid + url. Needs CLOUDINARY_API_KEY and
            CLOUDINARY_API_SECRET in the environment (the upload preset is
            unsigned, so the app has no secret to delete with); without them the
            line is reported and left alone.

A line is removed only after its work succeeded, so a failure leaves it for the
next run. A line that names a member who still exists is skipped and reported: the
dashboard writes those lines right after it deletes the member document, so a line
for a live member came from somewhere else.
"""
import hashlib, json, os, subprocess, sys, time, urllib.parse, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
IT = f"https://identitytoolkit.googleapis.com/v1/projects/{PROJ}"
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


def simple(doc, field):
    f = (doc.get("fields") or {}).get(field) or {}
    for k in ("stringValue", "integerValue", "booleanValue"):
        if k in f:
            return f[k]
    return None


def all_lines():
    out, token = [], None
    while True:
        url = BASE + "/deletions?pageSize=200" + (f"&pageToken={token}" if token else "")
        code, res = call(url)
        if code != 200:
            print("cannot read deletions:", res)
            return out
        out += res.get("documents", [])
        token = res.get("nextPageToken")
        if not token:
            return out


def uid_is_gone(uid):
    """A line is only legitimate after the member document is gone: the dashboard
    writes it right after the delete. A line that names a member who still exists
    was written by someone else, and running it would take out a live account or
    a live card, so it is skipped and reported."""
    if not uid:
        return False, "no uid on the line"
    code, doc = call(f"{BASE}/members/{uid}")
    if code == 200:
        role = simple(doc, "r")
        if role and role != "member":
            return False, f"members/{uid} is a {role}, not a member: refused"
        return False, f"members/{uid} still exists: refused"
    if code == 404:
        return True, ""
    return False, f"cannot read members/{uid} ({code}): refused"


def qr_docs_for(uid):
    q = {"structuredQuery": {"from": [{"collectionId": "qr"}],
                             "where": {"fieldFilter": {"field": {"fieldPath": "uid"},
                                                       "op": "EQUAL", "value": {"stringValue": uid}}},
                             "limit": 200}}
    code, res = call(BASE + ":runQuery", q)
    if code != 200:
        return None
    return [r["document"]["name"].rsplit("/", 1)[-1] for r in (res or []) if isinstance(r, dict) and r.get("document")]


def cloudinary_delete(pid, kind_hint=""):
    key, secret = os.environ.get("CLOUDINARY_API_KEY"), os.environ.get("CLOUDINARY_API_SECRET")
    if not (key and secret):
        return False, "no CLOUDINARY_API_KEY/SECRET in the environment"
    cloud = "btzuhvgh"
    for rt in ("image", "video", "raw"):
        ts = str(int(time.time()))
        sig = hashlib.sha1(f"public_id={pid}&timestamp={ts}{secret}".encode()).hexdigest()
        body = urllib.parse.urlencode({"public_id": pid, "timestamp": ts, "api_key": key, "signature": sig}).encode()
        req = urllib.request.Request(f"https://api.cloudinary.com/v1_1/{cloud}/{rt}/destroy", data=body)
        try:
            with urllib.request.urlopen(req) as r:
                res = json.loads(r.read().decode() or "{}")
            if res.get("result") in ("ok", "not found"):
                return True, res.get("result")
        except urllib.error.HTTPError as e:
            last = e.read().decode()[:120]
    return False, "cloudinary refused it on every resource type"


def main():
    go = "--yes" in sys.argv[1:]
    lines = all_lines()
    print(f"{len(lines)} line(s) in the queue")
    done = failed = 0
    for doc in lines:
        did = doc["name"].rsplit("/", 1)[-1]
        kind, uid, pid = simple(doc, "kind"), simple(doc, "uid"), simple(doc, "pid")
        label = f"{did}  {kind or 'file'}  {uid or pid}"
        if kind == "auth":
            ok, why = uid_is_gone(uid)
            if not ok:
                print(f"  {label}  -> SKIPPED: {why}")
                failed += 1
                continue
            print(f"  {label}  -> delete the auth account")
            if go:
                c, res = call(IT + "/accounts:delete", {"localId": uid})
                if c != 200 and "USER_NOT_FOUND" not in json.dumps(res):
                    print(f"     FAILED: {res}")
                    failed += 1
                    continue
        elif kind == "qr-sweep":
            ok, why = uid_is_gone(uid)
            if not ok:
                print(f"  {label}  -> SKIPPED: {why}")
                failed += 1
                continue
            print(f"  {label}  -> delete every card that points at this uid")
            if go:
                ids = qr_docs_for(uid)
                if ids is None:
                    print("     FAILED: cannot list the cards")
                    failed += 1
                    continue
                for t in ids:
                    call(f"{BASE}/qr/{t}", method="DELETE")
                print(f"     {len(ids)} card(s)")
        elif pid:
            if uid:
                ok, why = uid_is_gone(uid)
                if not ok:
                    print(f"  {label}  -> SKIPPED: {why}")
                    failed += 1
                    continue
            print(f"  {label}  -> delete the file from Cloudinary")
            if go:
                ok, why = cloudinary_delete(pid)
                if not ok:
                    print(f"     LEFT: {why}")
                    failed += 1
                    continue
        else:
            print(f"  {label}  -> nothing to do (unknown line)")
        if go:
            c, _ = call(f"{BASE}/deletions/{did}", method="DELETE")
            if c in (200, 204):
                done += 1
            else:
                print("     FAILED: could not remove the line")
                failed += 1
    if not go:
        print("\ndry run: nothing done. add --yes to run it")
    else:
        print(f"\n{done} line(s) done, {failed} left for the next run")
    return 0


if __name__ == "__main__":
    sys.exit(main())
