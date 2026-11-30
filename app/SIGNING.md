# Release signing (Scouts app)

Every build the user installs must be signed with the SAME key, or Android refuses the update.

## One-time setup (repo owner)

1. Create the keystore once and keep it safe (never commit it):

   ```
   keytool -genkeypair -v -keystore scouts-release.jks -alias scouts \
     -keyalg RSA -keysize 2048 -validity 10000
   ```

2. Base64 it: `base64 -w0 scouts-release.jks > keystore.b64`

3. In GitHub: Settings -> Secrets and variables -> Actions, add:
   - `KEYSTORE_BASE64` = contents of keystore.b64
   - `KEYSTORE_PASSWORD` = the store password
   - `KEY_ALIAS` = `scouts`
   - `KEY_PASSWORD` = the key password

4. Run the "Build APK" workflow. It produces `app-armeabi-v7a-release.apk` (for the Infinix)
   and `app-arm64-v8a-release.apk`.

## Local builds

Copy `app/android/key.properties.example` to `app/android/key.properties` and fill it in.
Without it, local release builds fall back to the debug key (fine for testing, not for sharing).
