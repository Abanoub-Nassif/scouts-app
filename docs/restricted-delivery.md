# Restricted delivery without paying — feasibility

Written 30 Nov 2026 for كشافة مارمينا وأبي سيفين. Sources: Cloudinary's own documentation
("Media access methods", updated 18 Nov 2026, and "Billing and plans") read today.

## The problem we actually have

Files are uploaded to Cloudinary with the default `upload` delivery type, which is a public CDN URL.
Our "admins only" library is a **listing** restriction: the rules decide who sees the card, and the
file itself stays fetchable by anyone who has the link. That is why the write-up keeps saying
"metadata restriction, not file privacy".

## What Cloudinary offers (from its docs)

- **Restrictive delivery types.** `private` requires a signed URL for the original but leaves
  derivatives public; `authenticated` requires a signed URL for both the original and derivatives.
- **Signed URLs** are the enforcement mechanism, and Cloudinary states plainly that signing
  "doesn't prevent link sharing - once a URL is exposed, anyone with it can access the asset".
- Signing needs the API secret, which must stay on a server. It can never live in the website or
  the app.

## Options, with the free constraints

| Option | How it works | Free? | Limits / cost |
|---|---|---|---|
| A. Status quo | Public URLs, rules decide the listing | Yes | No file privacy at all; anyone with a link can fetch |
| B. Signed URLs from a small serverless function | Function holds the API secret, checks the caller's Firebase ID token, returns a signed URL with a short expiry (e.g. 10 minutes); assets uploaded as `authenticated` | Yes, no card | Cloudinary free plan is **25 credits/month**, where 1 credit = 1 GB storage OR 1 GB image bandwidth OR 1 GB video bandwidth; Vercel Hobby covers the function. Existing assets must be re-uploaded or updated to the authenticated type |
| C. Proxy through the function | Function streams the bytes after checking the token, so the Cloudinary URL is never exposed | Yes, no card | Bandwidth is paid twice (Cloudinary fetch + Vercel egress), video through a serverless function is a poor fit (range requests, timeouts), and the free Cloudinary quota is the same 25 credits |
| D. Firebase Storage + rules + signed URLs from a Cloud Function | Native to Firebase | No | Cloud Functions need the Blaze plan (a card), so this is out |

## What I recommend

If the club needs files that only members can fetch, **option B for documents** (PDF and audio):
short-lived signed URLs minted per request, with the function refusing anyone whose ID token is not
a member. Keep the files themselves small; 25 credits a month is roughly 25 GB of delivery on the
free plan, which is plenty for a club this size, and PDFs are far cheaper than video.

For video, leave it as it is and accept that a member who can play it can also share the link, or
move video out of Cloudinary. Proxying video (option C) is the wrong trade on a free plan.

Two honest limits that no free option fixes:
1. Anything a member can open, they can save and re-share. Short expiry only limits the window.
2. A signed URL that leaks stays valid until it expires, so expiry should be minutes, not days.

## What changes in the app if we do it

- Uploads switch to `authenticated` (or a private flag), so the current public URLs stop working.
- One new endpoint: token in, signed URL out. The website, the PWA and the native app all call it
  instead of using the stored URL directly, and the PDF reader, covers and downloads all go through
  that path.
- The rules stay as they are; this is a separate layer.

None of this is built yet. It needs the user's decision because it changes how every file is served
and costs us the "just a link" simplicity.
