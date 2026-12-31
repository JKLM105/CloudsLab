#!/usr/bin/env bash
# Phase 5 — cloud tasks 1, 3, 4 in one go. Run from the repo root with an authenticated gcloud:
#   bash phase-5-firestore/deploy_phase5.sh
# Then (needs Application Default Credentials: gcloud auth application-default login):
#   python phase-5-firestore/run_phase5.py --chat-url $CHAT_URL
set -euo pipefail

export PROJECT=${PROJECT:-eurecomgpt-kleinhans-p3}
export REGION=us-central1
export IMAGE=$REGION-docker.pkg.dev/$PROJECT/eurecomgpt/chat:v2
gcloud config set project "$PROJECT"

echo "== Task 1: Firestore API + Native-mode database in nam5"
gcloud services enable firestore.googleapis.com
gcloud firestore databases describe --database='(default)' >/dev/null 2>&1 || \
  gcloud firestore databases create --database='(default)' --location=nam5 --type=firestore-native

echo "== Task 3: build the Firestore-backed image"
gcloud builds submit . --config=phase-5-firestore/cloudbuild.yaml --substitutions=_IMAGE=$IMAGE

echo "== Task 4: grant Firestore access, redeploy chat (env + flags kept)"
CR_SA=$(gcloud run services describe chat --region $REGION \
  --format='value(spec.template.spec.serviceAccountName)')
if [ -z "$CR_SA" ]; then   # empty = the default Compute Engine service account
  CR_SA=$(gcloud projects describe $PROJECT --format='value(projectNumber)')-compute@developer.gserviceaccount.com
fi
gcloud projects add-iam-policy-binding $PROJECT --member="serviceAccount:$CR_SA" \
  --role=roles/datastore.user --condition=None >/dev/null
gcloud run deploy chat --image "$IMAGE" --region $REGION
export CHAT_URL=$(gcloud run services describe chat --region $REGION --format='value(status.url)')
sleep 30
curl -s $CHAT_URL/health; echo
curl -s -X POST $CHAT_URL/chat -H 'Content-Type: application/json' \
     -d '{"session_id":"cli","message":"love and the king"}'; echo
echo "Done. CHAT_URL=$CHAT_URL"
