#!/usr/bin/env bash
# One-time setup, run in Google Cloud Shell by the project owner.
# Lets GitHub Actions of this one repository (main branch only) act as a service account that sends the app to Google Play.
# No key file is made. The service account gets no rights in Google Cloud; its Play Console rights are given in Play Console.
set -euo pipefail
P=gokonek-508015
REPO_ID=1485494173       # github.com/Louieadds/gokonek-app
OWNER_ID=128305058       # Louieadds
SA=play-publisher@$P.iam.gserviceaccount.com
N=$(gcloud projects describe $P --format='value(projectNumber)')
gcloud services enable androidpublisher.googleapis.com iamcredentials.googleapis.com sts.googleapis.com iam.googleapis.com --project $P
gcloud iam service-accounts describe $SA --project $P >/dev/null 2>&1 || gcloud iam service-accounts create play-publisher --project $P --display-name "GitHub to Google Play (gokonek-app)"
gcloud iam workload-identity-pools describe github --project $P --location global >/dev/null 2>&1 || gcloud iam workload-identity-pools create github --project $P --location global --display-name "GitHub"
gcloud iam workload-identity-pools providers describe gokonek-app --project $P --location global --workload-identity-pool github >/dev/null 2>&1 || \
gcloud iam workload-identity-pools providers create-oidc gokonek-app --project $P --location global --workload-identity-pool github \
  --issuer-uri "https://token.actions.githubusercontent.com" \
  --attribute-mapping "google.subject=assertion.sub,attribute.repository_id=assertion.repository_id" \
  --attribute-condition "assertion.repository_id=='$REPO_ID' && assertion.repository_owner_id=='$OWNER_ID' && assertion.ref=='refs/heads/main'"
for i in 1 2 3 4 5 6; do
  gcloud iam service-accounts add-iam-policy-binding $SA --project $P --role roles/iam.workloadIdentityUser \
    --member "principalSet://iam.googleapis.com/projects/$N/locations/global/workloadIdentityPools/github/attribute.repository_id/$REPO_ID" >/dev/null && break
  sleep 10
done
echo "ALL DONE number=$N account=$SA"
gcloud iam service-accounts get-iam-policy $SA --project $P --format=json | tr -d '\n '
echo
