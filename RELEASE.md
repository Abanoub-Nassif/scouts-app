# Releases

How a Scouts app release is built and published. Read this before touching a version number.

## The only way to publish

1. Bump `version` in `app/pubspec.yaml` (for example `1.0.15+16`). The number after `+` is the
   Android `versionCode` and must always go up.
2. Commit and push to `main`.
3. Push a tag that matches the pubspec version, e.g. `v1.0.15` (the tag must be `v` + version,
   or the workflow stops in its `check` job).
4. The `Release APK` workflow (`.github/workflows/release.yml`) builds the APK, signs it, and
   creates the GitHub Release with the asset `scouts-<tag>.apk`.
5. Copy the size and sha256 the workflow prints in its step summary into `download/release.json`,
   commit, push, and let GitHub Pages publish.

## The signing key

- The real release keystore lives only in the repository's GitHub Actions secrets:
  `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`. The `Build APK` workflow
  writes it to a temporary file on the runner and never prints it.
- Expected certificate: `CN=Kashfat Marmina, O=Scouts, L=Shubra El Kheima, C=EG`,
  SHA-256 `88f42d82d93d7db0a36544dbebe9b6dbf91bef1c036d79b0044ac2d296fdbade`.
  Check any APK with `apksigner verify --print-certs <file>.apk` before calling it shippable.
- Keep an offline backup of the keystore and its passwords. If the key is lost, the app can never
  be updated again under the same package name, only reinstalled as a new app.

## Never publish a local build

Local release builds are for smoke testing only. `app/android/app/build.gradle` refuses a release
build when no keystore is configured, and any local APK signed with a throwaway key must not be
uploaded anywhere: Android refuses to install an update whose certificate differs from the
installed app, so a wrong-key release reaches the user as "التطبيق ليس مثبتًا" and blocks every
later update until they uninstall and reinstall.

That is exactly what happened on 2026-12-10 with 1.0.14: it was built and published locally with a
test key, so it could not install over 1.0.13. 1.0.15 was rebuilt from CI and fixed it.

## Checklist before telling anyone a release is out

- `apksigner verify --print-certs` shows the certificate SHA-256 above.
- `aapt2 dump badging` shows the expected `versionName` and `versionCode`.
- The release is `Latest`, not a draft and not a pre-release, and no older version is still listed.
- `download/release.json` on the live site carries the new url, byte size and sha256.
- Downloading the asset gives the same byte size and sha256.
