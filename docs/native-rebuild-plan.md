# Native rebuild plan — كشافة مارمينا وأبي سيفين

Written 30 Nov 2026, after the user asked for the app to be rebuilt from scratch.
Website first is the current order; this plan starts once the web batch is accepted and deployed.

## What "rebuild from scratch" means here

Keep the account, the data and the working installs. Replace the app's source with a new,
cleaner implementation that mirrors the finished website, screen for screen, control for control.
A rewrite does not guarantee fewer bugs, so the acceptance below is about tested parity, not about
the code being new.

## Preserve before touching anything

| Item | How it is preserved |
|---|---|
| Current source | `git tag native-pre-rebuild-2026-11-30` on the last known-good commit, plus a `native-legacy` branch |
| Release + signing identity | `android/key.properties` and the keystore stay exactly as they are; `applicationId com.marmina.scouts` and the signing config are reused by the new project, so an update installs over the old app and keeps its data |
| Firebase project | `scouts-marmina` untouched: same collections, same rules, no migration |
| Users and content | No backend deletion, no token rotation, no re-issue of QR cards; existing installs keep working |
| Version | Starts at 1.0.2+3 (the current is 1.0.1+2), single universal APK (armeabi-v7a + arm64-v8a) |

## What is reused, not rewritten

These already work and were reviewed; rebuilding them would only add risk:

- `data.dart` — Firestore mapping, admins-only subscriptions, session persistence
- `pdfviewer.dart` / `pdfcover.dart` — in-app PDF rendering with the 25 MB cap, `%PDF-` validation, serial covers, bounded cover cache
- `crop.dart`, `photo.dart`, `card_export.dart` — photo pick/crop, membership card PNG and share
- `qr.dart`, `age.dart`, `netnote.dart`
- The Android project config, signing, package name and CI workflow

## What gets rebuilt

- Navigation shell: one router with the same five surfaces as the website (home, news, library, profile, post/item/reader as pushed routes)
- News: post cards, the new post page with stacked images, the image viewer (zoom, pan, download)
- Library: the same filter chips, item page, download/offline states, storage-hydration state
- Reader: the same controls and the same "صفحة X من Y" counter
- Loading: skeletons driven by real data readiness, empty state only after a settled empty result, retry on failure
- Dashboard: the same panels and gates as the web dashboard
- Inline audio player (still owed on native)

## Parity acceptance

The website is the spec. The rebuild is accepted only when, for every row of
`docs/button-inventory.md`, the app produces the same outcome on a real device, including the
negative and navigation paths:

1. **Every web control has a native counterpart** with the same label in Arabic and the same result.
2. **Role paths:** member, stage admin, super admin and owner each see only what the web shows them; the dashboard entry, the admins-only items and the member edit rights match.
3. **Media:** PDF opens in the in-app reader (never a WebView, never an external browser), images open in the viewer with zoom/pan/download, video shows a poster and plays, audio plays inline.
4. **Offline:** a downloaded item opens with the network off after a cold start; an item that is not downloaded says it needs a network; the library still lists what was visible before the connection dropped.
5. **Truthful downloads:** success is reported only after a real saved file; a refused or wrong-type response never shows as saved.
6. **Navigation:** back returns to the right screen with its scroll position; closing the viewer returns to the same post.
7. **Visual parity:** side-by-side screenshots of web and app for each screen, same colours, fonts, spacing and wording.

## How it is tested

| Layer | What | Where |
|---|---|---|
| Unit | age, PDF validation, download state machine, data mapping | `flutter test` in CI |
| Widget | each screen renders its controls and the gates hide what they should | `flutter test` in CI |
| Build | debug and release APK, universal, both ABIs | GitHub Actions |
| Device | the seven acceptance items above | the user's phone, or a device run when one is available |

## Known limits, stated up front

- **No emulator and no device on this machine.** I can prove compilation and unit/widget tests, not real-device behaviour. The user's phone is the only real-device check we have, so his runs are part of acceptance, not a formality.
- **Local release builds are impossible here** (no keystore access on this machine); CI is the compile proof.
- **CI is currently red** at the "Build split APKs" step. The reviewer's reading, which I have not been able to confirm because the logs need auth, is a toolchain mismatch: pdfx 2.9.1 is built with AGP 8.5.2 / Kotlin 1.9.23 / compileSdk 35, while the app is on AGP 8.1.0 / Kotlin 1.8.22 / Gradle 8.3 / compileSdk 34. The rebuild will pin the toolchain deliberately (Gradle 8.7+, AGP 8.5+, Kotlin 1.9.23, compileSdk 35) instead of discovering it again.
- The build machine has about 2 GB of RAM, so only one Flutter/Gradle job at a time.
- The user's phone is an Infinix HOT 9 Play on 32-bit armv7, so the universal APK must keep armeabi-v7a.

## Order of work

1. Tag and branch the current source; confirm the tag builds (CI green is the gate).
2. New shell + router + the five surfaces with the website's visual language.
3. News, post page, image viewer, video cards.
4. Library, item page, download/offline states, hydration state.
5. Reader with the website's controls.
6. Dashboard and role gates.
7. Inline audio.
8. Full parity pass against the inventory, screenshots side by side, then a release build for the user to install.

Each step is reported with screenshots and the tested/untested split, the same way the website work has been.
