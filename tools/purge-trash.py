#!/usr/bin/env python3
"""Delete trash copies older than 30 days.

Every member delete leaves a copy in `trash` so a wrong delete can be undone.
The copy is only useful for a while, so it goes after 30 days. Run it from a
checkout of this repo, in a shell that already holds project credentials
(Google Cloud Shell is the easy one):

  python3 tools/purge-trash.py            # list what is older than 30 days
  python3 tools/purge-trash.py --yes      # delete it

Dry run by default. Nothing younger than 30 days is ever touched.
"""
import json, subprocess, sys, time, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "Content-Type": "application/json",
        "X-Goog-User-Project": PROJ}
DAYS = 30


def call(url, method="GET"):
    req = urllib.request.Request(url, method=method, headers=HDRS)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode()[:300]}


def val(doc, field):
    f = (doc.get("fields") or {}).get(field) or {}
    for k in ("stringValue", "integerValue", "booleanValue"):
        if k in f:
            return f[k]
    return None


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


def main():
    go = "--yes" in sys.argv[1:]
    cutoff = (time.time() - DAYS * 86400) * 1000
    docs = all_trash()
    old = [d for d in docs if isinstance(val(d, "ts"), int) and val(d, "ts") < cutoff]
    print(f"{len(docs)} in trash, {len(old)} older than {DAYS} days")
    for d in old:
        did = d["name"].rsplit("/", 1)[-1]
        when = time.strftime("%Y-%m-%d", time.gmtime(val(d, "ts") / 1000))
        print(f"  {did}  {val(d, 'n')}  deleted {when} by {val(d, 'by')}")
        if go:
            c, res = call(f"{BASE}/trash/{did}", "DELETE")
            print("   deleted" if c in (200, 204) else f"   FAILED: {res}")
    if not go:
        print("\ndry run: nothing deleted. add --yes to delete these")
    return 0


if __name__ == "__main__":
    sys.exit(main())
