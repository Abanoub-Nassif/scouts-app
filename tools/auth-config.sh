#!/bin/bash
# Sets Auth password policy (min 10, enforced on sign-up/change) and email-enumeration protection. Run in Cloud Shell.
P=scouts-marmina
T=$(gcloud auth print-access-token)
curl -s -X PATCH "https://identitytoolkit.googleapis.com/admin/v2/projects/$P/config?updateMask=passwordPolicyConfig,emailPrivacyConfig" \
 -H "Authorization: Bearer $T" -H "X-Goog-User-Project: $P" -H 'Content-Type: application/json' \
 -d '{"passwordPolicyConfig":{"passwordPolicyEnforcementState":"ENFORCE","passwordPolicyVersions":[{"customStrengthOptions":{"minPasswordLength":10,"maxPasswordLength":128}}]},"emailPrivacyConfig":{"enableImprovedEmailPrivacy":true}}' | grep -E 'passwordPolicy|minPassword|enableImproved|error|message|"code"' | head -12
echo DONE-AUTHCFG
