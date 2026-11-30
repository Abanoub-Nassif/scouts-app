# App Check feasibility (not enabled)

Goal: make Firestore, Auth and Storage calls accept only requests from the real site or the real app.

Free options
- Web: reCAPTCHA v3 provider (free tier is plenty for a scout group). Needs a site key, added in the Firebase console, and `firebase.appCheck().activate(siteKey)` in app.js/cloud.js plus the App Check script from gstatic (CSP already allows gstatic scripts).
- Android: Play Integrity provider (free, needs the app distributed through Play or a registered signing cert) or the debug provider for test builds. A sideloaded APK from GitHub does not pass Play Integrity, so only the debug provider works for it, and that gives no real protection.

Why it is not switched on
- Enforcement is a console switch. If enforcement is turned on before every client sends tokens, the site, the installed PWAs and the APK all stop working.
- Sideloaded APK distribution (decided by the user) cannot pass Play Integrity, so enforcing would lock Android users out.
- The security rules already limit what each role can read or write, and the browser and Android keys are restricted by referrer and by package + SHA-1.

Recommendation
Enable App Check on the web only, in "monitor" mode first, after the user creates a reCAPTCHA v3 key. Skip Android until the app is on Google Play.
