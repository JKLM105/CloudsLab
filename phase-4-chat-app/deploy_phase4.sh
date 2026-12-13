#!/usr/bin/env bash
# Phase 4 — cloud tasks 1, 3–8 in one go. Run from the repo root (Cloud Shell or any shell with
# an authenticated gcloud):   bash phase-4-chat-app/deploy_phase4.sh
#
# Deployed in project eurecomgpt-kleinhans-p3, next to the Phase-3 BigQuery table and bucket.
# The Phase-2 model is read over public HTTPS from the Phase-2 bucket (eurecomgpt-kleinhans-511408).
set -euo pipefail

export PROJECT=${PROJECT:-eurecomgpt-kleinhans-p3}
export REGION=us-central1
export IMAGE=$REGION-docker.pkg.dev/$PROJECT/eurecomgpt/chat:v1
export MODEL_URL=${MODEL_URL:-https://storage.googleapis.com/eurecomgpt-kleinhans-511408-eurecomgpt/model.safetensors}
export BQ_TABLE=$PROJECT.eurecomgpt.tfidf
export BUCKET=$PROJECT-eurecomgpt
gcloud config set project "$PROJECT"

echo "== Task 1: enable APIs"
gcloud services enable run.googleapis.com artifactregistry.googleapis.com \
  cloudbuild.googleapis.com bigquery.googleapis.com storage.googleapis.com

echo "== Prerequisites: bucket (public) + BigQuery tfidf table (only if missing)"
if ! bq --project_id=$PROJECT show $PROJECT:eurecomgpt.tfidf >/dev/null 2>&1; then
PARQUET_URL=https://storage.googleapis.com/eurecomgpt-kleinhans-p3-eurecomgpt/tfidf.parquet
gcloud storage buckets describe gs://$BUCKET >/dev/null 2>&1 || \
  gcloud storage buckets create gs://$BUCKET --location=US --uniform-bucket-level-access
gcloud storage buckets add-iam-policy-binding gs://$BUCKET --member=allUsers \
  --role=roles/storage.objectViewer >/dev/null
curl -sf -o /tmp/tfidf.parquet $PARQUET_URL
gcloud storage cp /tmp/tfidf.parquet gs://$BUCKET/tfidf.parquet
bq --project_id=$PROJECT --location=US mk -f --dataset $PROJECT:eurecomgpt
bq --project_id=$PROJECT --location=US load --replace --source_format=PARQUET \
  $PROJECT:eurecomgpt.tfidf gs://$BUCKET/tfidf.parquet
bq --project_id=$PROJECT query --use_legacy_sql=false --format=csv \
  "SELECT COUNT(*) AS n FROM \`$BQ_TABLE\`"
fi

echo "== Task 3: build + push the image"
gcloud artifacts repositories describe eurecomgpt --location=$REGION >/dev/null 2>&1 || \
  gcloud artifacts repositories create eurecomgpt --repository-format=docker --location=$REGION
gcloud builds submit phase-4-chat-app --tag "$IMAGE"

echo "== Task 4: deploy to Cloud Run + grant BigQuery access"
gcloud run deploy chat --image "$IMAGE" --region $REGION --allow-unauthenticated \
  --min-instances=0 --max-instances=1 --cpu-boost --memory=1Gi --port=8080 \
  --set-env-vars="MODEL_URL=$MODEL_URL,BQ_TABLE=$BQ_TABLE"
export CHAT_URL=$(gcloud run services describe chat --region $REGION --format='value(status.url)')
export CR_SA=$(gcloud run services describe chat --region $REGION \
  --format='value(spec.template.spec.serviceAccountName)')
if [ -z "$CR_SA" ]; then   # empty = the default Compute Engine service account
  CR_SA=$(gcloud projects describe $PROJECT --format='value(projectNumber)')-compute@developer.gserviceaccount.com
fi
echo "CHAT_URL=$CHAT_URL  CR_SA=$CR_SA"
for role in roles/bigquery.jobUser roles/bigquery.dataViewer; do
  gcloud projects add-iam-policy-binding $PROJECT --member="serviceAccount:$CR_SA" \
    --role=$role --condition=None >/dev/null
done
sleep 30
curl -sf -X POST $CHAT_URL/chat -H 'Content-Type: application/json' \
     -d '{"session_id":"cli","message":"love and the king"}'; echo

echo "== Task 5: custom least-privilege role in place of dataViewer"
gcloud iam roles describe chatBigQueryReader --project=$PROJECT >/dev/null 2>&1 || \
  gcloud iam roles create chatBigQueryReader --project=$PROJECT --title="Chat BigQuery Reader" \
    --permissions=bigquery.tables.get,bigquery.tables.getData --stage=GA
gcloud projects add-iam-policy-binding $PROJECT --member="serviceAccount:$CR_SA" \
  --role="projects/$PROJECT/roles/chatBigQueryReader" --condition=None >/dev/null
gcloud projects remove-iam-policy-binding $PROJECT --member="serviceAccount:$CR_SA" \
  --role="roles/bigquery.dataViewer" >/dev/null
sleep 60
curl -sf -X POST $CHAT_URL/chat -H 'Content-Type: application/json' \
     -d '{"session_id":"cli","message":"love and the king"}'; echo

echo "== Task 6: host the UI on Cloud Storage"
gcloud storage cp phase-4-chat-app/ui/index.html gs://$BUCKET/index.html
export UI_URL=https://storage.googleapis.com/$BUCKET/index.html
curl -s -o /dev/null -w "UI: HTTP %{http_code} $UI_URL\n" $UI_URL

echo "== Task 7: report step 1"
${PYTHON:-python3} phase-4-chat-app/make_report.py --chat-url $CHAT_URL --ui-url $UI_URL
BEFORE=$(python3 -c "import json;print(json.load(open('submission/phase4_report.json'))['before']['instance'])")

echo "== Task 8: force a fresh instance (new revision), then recheck"
gcloud run services update chat --region $REGION --update-env-vars=BOUNCE=$(date +%s)
for i in $(seq 1 30); do
  NOW=$(curl -s $CHAT_URL/health | python3 -c "import sys,json;print(json.load(sys.stdin)['instance'])")
  [ "$NOW" != "$BEFORE" ] && break
  sleep 10
done
echo "instance before=$BEFORE now=$NOW"
${PYTHON:-python3} phase-4-chat-app/make_report.py --recheck
cat submission/phase4_report.json
echo
echo "Done. CHAT_URL=$CHAT_URL"
echo "UI: $UI_URL  (paste CHAT_URL into its first field)"
