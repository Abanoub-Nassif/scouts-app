#!/bin/bash
# Creates an Android-restricted API key (package + release cert SHA-1) for the scouts app. Run in Cloud Shell.
set -e
gcloud config set project scouts-marmina -q >/dev/null 2>&1
gcloud services api-keys create --display-name="Android key (scouts)" \
 --allowed-application=sha1_fingerprint=224BFA3EB388FA12DB0D4A3ADAEF6917A92DCC83,package_name=com.marmina.scouts \
 --api-target=service=identitytoolkit.googleapis.com --api-target=service=securetoken.googleapis.com \
 --api-target=service=firestore.googleapis.com --api-target=service=firebaseinstallations.googleapis.com \
 --api-target=service=fcmregistrations.googleapis.com 2>&1 | tail -4
K=$(gcloud services api-keys list --filter='displayName:Android' --format='value(name)' | head -1)
echo KEYSTR; gcloud services api-keys get-key-string "$K" --format='value(keyString)'
