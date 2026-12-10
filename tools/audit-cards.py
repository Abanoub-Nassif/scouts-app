#!/usr/bin/env python3
"""Audit login cards against members, read-only (Cloud Shell).

  git clone https://github.com/Abanoub-Nassif/scouts-app && cd scouts-app
  python3 tools/audit-cards.py            # summary + the broken members
  python3 tools/audit-cards.py --json     # machine readable
  python3 tools/audit-cards.py --show-tokens   # print whole card tokens

A member can hold a card token (members/{uid}.tok) while the qr/<token>
document that actually holds the credentials is missing. That member's card
prints and looks right, but scanning it fails with "الكارت مش شغال، جرب
تاني", and "إصدار كارت جديد" refuses with "الكارت القديم مش موجود".

This script only reads. It never writes, updates or deletes anything: it
lists members and qr documents and compares them. Every call it makes is a
GET. Needs a shell that already holds project credentials (Cloud Shell is
the easy one).
"""
import json, subprocess, sys, urllib.request, urllib.error

PROJ = "scouts-marmina"
BASE = f"https://firestore.googleapis.com/v1/projects/{PROJ}/databases/(default)/documents"
TOK = subprocess.check_output(["gcloud", "auth", "print-access-token"], text=True).strip()
HDRS = {"Authorization": "Bearer " + TOK, "X-Goog-User-Project": PROJ}


def get(url):
    """One read. Nothing in this script may use any other method."""
    req = urllib.request.Request(url, method="GET", headers=HDRS)
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code} on {url.split('/documents')[-1]}: {e.read().decode()[:200]}")


def listing(collection):
    """Every document in a collection, following page tokens."""
    out, token = {}, None
    while True:
        url = f"{BASE}/{collection}?pageSize=300"
        if token:
            url += "&pageToken=" + token
        page = get(url)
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
    as_json = "--json" in args
    show_tokens = "--show-tokens" in args

    members = listing("members")
    cards = listing("qr")

    broken, cardless, orphans, mismatched, badlen = [], [], [], [], []
    OK_LEN = (24, 26)
    for uid, m in members.items():
        tok = val(m, "tok")
        row = {"uid": uid, "code": val(m, "code"), "name": val(m, "n"), "role": val(m, "r") or "member"}
        if tok and len(tok) not in OK_LEN:
            badlen.append({**row, "token": tok if show_tokens else tok[:4] + "…", "length": len(tok)})
        if not tok:
            cardless.append(row)
        elif tok not in cards:
            row["token"] = tok if show_tokens else tok[:4] + "…" + f" ({len(tok)} chars)"
            broken.append(row)
    for tok, c in cards.items():
        uid = val(c, "uid")
        if len(tok) not in OK_LEN:
            badlen.append({"uid": uid, "code": val(members.get(uid, {}), "code"), "name": val(members.get(uid, {}), "n"),
                           "token": tok if show_tokens else tok[:4] + "…", "length": len(tok)})
        if uid not in members:
            orphans.append({"token": tok if show_tokens else tok[:4] + "…", "uid": uid})
        elif val(members[uid], "tok") != tok:
            mismatched.append({"token": tok if show_tokens else tok[:4] + "…", "uid": uid,
                               "name": val(members[uid], "n")})

    report = {
        "members": len(members),
        "cards": len(cards),
        "members_with_card_token": len(members) - len(cardless),
        "broken_cards_no_credentials": broken,
        "members_without_any_card": cardless,
        "cards_with_no_member": orphans,
        "cards_not_matching_members_token": mismatched,
        "tokens_with_wrong_length": badlen,
    }
    if as_json:
        print(json.dumps(report, ensure_ascii=False, indent=1))
        return

    print(f"members: {report['members']}   cards (qr docs): {report['cards']}   members holding a token: {report['members_with_card_token']}")
    print(f"BROKEN cards (token on the member, no qr document): {len(broken)}")
    for r in broken:
        print(f"  {r['code'] or '—':8} {r['role']:7} {r['name'][:28]:28} token {r['token']}")
    print(f"members with no card at all: {len(cardless)}")
    print(f"qr documents with no member: {len(orphans)}")
    print(f"qr documents that no longer match the member's token: {len(mismatched)}")
    print(f"tokens with the wrong length (not 24 or 26): {len(badlen)}")
    for r in badlen:
        print(f"  {r['code'] or '—':8} {r['name'][:28]:28} token {r['token']} طول غلط ({r['length']})")
    print("\nRepair path for a broken card (needs a write, so decide first):")
    print("  re-mint qr/<token> with {e, uid, p} for that member, or run")
    print("  tools/owner-card.py for the owner account.")


if __name__ == "__main__":
    main()
