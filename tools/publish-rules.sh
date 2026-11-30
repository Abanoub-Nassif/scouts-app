#!/usr/bin/env bash
# Publish firestore.rules to the project using the signed-in gcloud identity.
# Run inside Google Cloud Shell (it already has gcloud + project credentials):
#   curl -sL https://raw.githubusercontent.com/Abanoub-Nassif/scouts-app/main/tools/publish-rules.sh | bash
set -euo pipefail
PROJ="${1:-scouts-marmina}"
BASE="https://firebaserules.googleapis.com/v1/projects/$PROJ"
TOKEN="$(gcloud auth print-access-token)"
# pull through the contents API: raw.githubusercontent serves a stale copy for minutes
curl -fsSL -o /tmp/firestore.rules.json "https://api.github.com/repos/Abanoub-Nassif/scouts-app/contents/firestore.rules?ref=main"
python3 -c "import json,base64;d=json.load(open('/tmp/firestore.rules.json'));open('/tmp/firestore.rules','w',encoding='utf-8').write(base64.b64decode(d['content']).decode())"
echo "rules bytes: $(wc -c < /tmp/firestore.rules)"
echo "rules sha256: $(sha256sum /tmp/firestore.rules | cut -c1-16)"
python3 - "$TOKEN" "$BASE" <<'PY'
import json,sys,urllib.request,urllib.error
token,base=sys.argv[1],sys.argv[2]
rules=open('/tmp/firestore.rules',encoding='utf-8').read()
def call(method,url,body=None):
    data=json.dumps(body).encode() if body is not None else None
    req=urllib.request.Request(url,data=data,method=method,
        headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'})
    try:
        with urllib.request.urlopen(req) as r:
            raw=r.read().decode()
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        print('HTTP',e.code,e.read().decode()[:900]); raise SystemExit(1)
rels=call('GET',base+'/releases').get('releases',[])
names=[r['name'] for r in rels if r['name'].endswith('/releases/cloud.firestore')]
if not names:
    print('no cloud.firestore release; found:',[r['name'] for r in rels]); raise SystemExit(1)
import os
if os.environ.get('RULESET'):
    rs={'name':base+'/rulesets/'+os.environ['RULESET']}
else:
    rs=call('POST',base+'/rulesets',{'source':{'files':[{'name':'firestore.rules','content':rules}]}})
print('ruleset:',rs['name'])
call('PATCH',base+'/releases/cloud.firestore?updateMask=rulesetName',
     {'release':{'name':names[0],'rulesetName':rs['name']},'updateMask':'rulesetName'})
print('PATCHED ok ->',names[0])
PY

# composite indexes the app's ordered feeds need (idempotent)
for spec in "posts s" "library s" "posts adm"; do
  set -- $spec
  gcloud firestore indexes composite create --project="$PROJ" --collection-group="$1" \
    --query-scope=COLLECTION --field-config=field-path="$2",order=ascending \
    --field-config=field-path=ts,order=descending --async 2>&1 | tail -2 || true
done
echo "indexes requested"
