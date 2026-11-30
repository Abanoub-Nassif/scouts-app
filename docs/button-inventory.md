# Button inventory — كشافة مارمينا وأبي سيفين

Built 30 Nov 2026 from the branch `web-reader`. The enumeration ran at commit ac35289 (stamp -49, sw v70); the document itself was committed at 2a38e13 and the branch HEAD is f68434d after the plan docs. Code is unchanged since ac35289.
Method: every visible control was enumerated from the live DOM at 390px (owner account and
test accounts), then each one's behaviour was checked against the code and against the
automated tests in `~/w/test` that ran today.

Status legend
- **VERIFIED** — an automated test exercised it today and asserted the outcome.
- **PARTIAL** — it works in the tested path, but at least one branch (error, permission, offline) is unexercised.
- **UNEXERCISED** — the control exists and is wired, but no test drove it today.
- **UNTESTED (device)** — native only; no device or emulator was available.

---

## 1. Login / entry (website)

| Control | What it does | Status |
|---|---|---|
| حقل الاسم | Name field, trimmed; empty blocks submit | PARTIAL |
| حقل كلمة السر | Password field | PARTIAL |
| زر الدخول | Signs in with Firebase; wrong credentials show an Arabic error | PARTIAL |
| دخول بالاسم (من صفحة QR) | Switches to the name/password form | UNEXERCISED |
| مسح كارت QR | Opens the camera scanner | UNTESTED (no camera in headless Chrome) |
| ارفع صورة QR من الملفات | Picks an image and decodes the QR from it | UNEXERCISED |
| رجوع (QR) | Returns to login | UNEXERCISED |

## 2. Home / الأخبار / المكتبة (member)

| Control | What it does | Status |
|---|---|---|
| تبويبات الأسفل (4) | Navigate home / news / library / profile; the indicator animates | VERIFIED |
| بطاقة خبر | Opens the post page (`#post=<id>`) | VERIFIED |
| صورة داخل منشور | Opens the image viewer | VERIFIED |
| بطاقة فيديو | Poster + play badge + tag; tap opens the post and starts playback | VERIFIED |
| المزيد (من الأخبار) | Goes to the news tab | VERIFIED |
| المزيد (من المكتبة) | Goes to the library tab | VERIFIED |
| شرائح المكتبة (الكل / PDF / فيديو / صوت / المحمّل) | Filters the list; «المحمّل» lists only saved items | PARTIAL (المحمّل was verified before the storage-hydration change; needs a re-run) |
| بطاقة ملف | Opens the item page | VERIFIED |
| بطاقة صوت | Mini player on Home opens the item page (no playback on Home) | UNEXERCISED |
| اسم/صورة العضو (رأس الصفحة) | Static display, no navigation | VERIFIED |
| Footer «Made with ❤️ by Abanoub Nassif» | Opens the GitHub profile | UNEXERCISED |

## 3. Item page

| Control | What it does | Status |
|---|---|---|
| افتح الآن (PDF) | Opens the reader page; never downloads | VERIFIED |
| شغّل الآن (فيديو/صوت) | Plays inline; toggles to إيقاف الآن | PARTIAL (video verified earlier, audio not re-run today) |
| تحميل | Fetches with `no-store`, validates `%PDF-` for PDFs, saves a real file | VERIFIED |
| بنتحقق من التنزيلات… | Disabled state while the saved-downloads index loads | VERIFIED (forced 22 s storage delay) |
| ✓ محمّل على موبايلك | Shown only after the index confirms the item is saved | VERIFIED (cold offline run) |
| مسح التحميل من الموبايل | Deletes the saved copy | UNEXERCISED today |
| رجوع | Returns to the previous page at its previous scroll | VERIFIED |

## 4. PDF reader

| Control | What it does | Status |
|---|---|---|
| الصفحة اللي قبلها / اللي بعدها | Page navigation, disabled at the ends | VERIFIED |
| صفحة [n] من N | Jump to a typed page; invalid input reverts | VERIFIED |
| تصغير / تكبير | 100%→400% in 25% steps, grouped with the percentage button | VERIFIED |
| 100% (ملائم للشاشة) | Resets to fit-width | VERIFIED |
| تحميل | Saves the real PDF file | VERIFIED |
| رجوع | Back to the item page | VERIFIED |
| Offline open | Renders from the saved copy with the self-hosted pdf.js | VERIFIED |

## 5. Post page + image viewer

| Control | What it does | Status |
|---|---|---|
| بطاقة المنشور (نص) | Opens the post with the full text and every image stacked | VERIFIED |
| صورة داخل المنشور | Opens the viewer at that image | VERIFIED |
| تشغيل الفيديو داخل المنشور | Native controls, poster frame | PARTIAL |
| زرا + و − (المشاهد) | Toolbar zoom, 100–400% in steps | VERIFIED (100%→196%) |
| قرصة بإصبعين (المشاهد) | Pinch zoom | UNEXERCISED (no touch gesture in the test) |
| ضغطة مزدوجة (المشاهد) | Double-tap toggles zoom | UNEXERCISED |
| عجلة الماوس مع Ctrl (المشاهد) | Wheel zoom on desktop | UNEXERCISED |
| سحب الصورة | Pans when zoomed | VERIFIED (drag moved the image at 140%) |
| تحميل (المشاهد) | Saves that image; refuses non-image responses | VERIFIED (111,839-byte JPEG) |
| إغلاق | Closes and keeps the post and its scroll position | VERIFIED |
| رجوع من المنشور | Returns to the feed at the previous scroll | VERIFIED |

## 6. Profile

| Control | What it does | Status |
|---|---|---|
| تغيير الصورة الشخصية | Pick → crop → save to the account | PARTIAL (saving to the account was verified this morning; the new face-crop display was verified today) |
| فتح الداشبورد | Visible to admins only; opens the dashboard | VERIFIED — owner sees it; a member account shows no block at all, and a forced `#dash` hash lands back on the profile |
| كارت العضوية (حفظ/مشاركة) | Saves a PNG, shares via the share sheet | PARTIAL |
| خروج | Signs out, clears the cached session | UNEXERCISED today |

## 7. Dashboard (admin)

| Control | What it does | Status |
|---|---|---|
| القائمة / قفل القائمة | Opens and closes the side menu | UNEXERCISED |
| لوحات: نظرة عامة، الأعضاء، المنشورات، المكتبة، الأدمنز | Switch panels | VERIFIED (owner, all five rendered) |
| فلاتر المراحل (كل المراحل/أشبال/كشافة/متقدم) | Filters the panel by stage | UNEXERCISED |
| نشر جديد + خبر/ملف/صوتية/فيديو جديد | Opens the publish sheet with the right type | UNEXERCISED today (verified earlier in the day) |
| دور بالاسم أو الكود أو الرقم | Member search | UNEXERCISED |
| عضو جديد | Adds a member and issues a password | UNEXERCISED today (verified earlier) |
| تحميل QR الكل PDF | Builds a PDF of every member card | UNEXERCISED |
| إبطال كل الكروت | Revokes every card token (double confirmation) | UNEXERCISED — destructive, do not run without explicit approval |
| تثبيت / مسح (منشور وملف) | Pin or delete an item | UNEXERCISED today |
| بطاقة العضو | Opens the member card with its QR | UNEXERCISED |

## 8. Native app (Flutter) — what exists today

No device or emulator was available, so **every native control is UNTESTED (device)**.
This is the current implementation, not the target: the app on this branch has 2,935 lines across
10 files (`main`, `screens`, `dash`, `data`, `qr`, `photo`, `crop`, `card_export`, `age`, `netnote`).

What exists now:

- Splash, then login: name + password, QR scan, and QR from the gallery
- Four tabs — home, news, library, profile — with a bottom nav bar and the "Made with" footer
- News: cards with text and `Image.network` media (no post page, no image viewer, no video playback)
- Library: grid with covers/posters, item actions, download to the device
- Profile: membership card with QR, photo change with crop, save/share card, dashboard entry for admins, sign out
- Dashboard page (`dash.dart`): the panels it currently has
- No in-app PDF reader on this branch (the pdfx viewer lives on branch `v101-pdf-viewer`)
- No audio playback and no video player package at all: inline audio and video are **not implemented**
- No image viewer with zoom/pan, and no separate post page

What the rebuild must add to reach parity with the website: post page, image viewer, video cards
with poster and playback, inline audio, the in-app PDF reader, the reader controls, the
data-driven skeletons, the storage-hydration state and the offline availability wording.

---

## Known gaps in coverage

1. Member-role negative paths: the profile dashboard entry and the `#dash` route were verified
   against a member account today. The Firestore rules-level denial (a member querying another
   stage's records directly) is NOT verified — the new ruleset is not published yet.
2. Destructive admin actions (إبطال كل الكروت، مسح) are not exercised.
3. Camera QR scanning cannot run in headless Chrome.
4. Everything native.
