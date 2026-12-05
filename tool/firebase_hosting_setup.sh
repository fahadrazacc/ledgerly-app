#!/usr/bin/env bash
# One-time Google Cloud setup for Firebase Hosting on reckip.com subdomains (all RecKip apps).
# Run in Cloud Shell as a project owner: creates each prod Hosting site, a keyless GitHub Actions
# deploy identity (Workload Identity Federation, locked to one repo id), the custom domains,
# and adds the subdomain to Firebase Auth authorized domains. Safe to re-run.
T=$(gcloud auth print-access-token)
api(){ curl -s -H "Authorization: Bearer $T" -H "x-goog-user-project: $PRJ" -H "Content-Type: application/json" "$@"; }
H=https://firebasehosting.googleapis.com/v1beta1
for row in "spend spend-app 1465680828" "pass pass-app 1470777952" "vault reckipvault-app 1479734079"; do
set -- $row; P=$1; REPO=$2; RID=$3; PRJ=reckip-$P-prod; SA=github-deploy@$PRJ.iam.gserviceaccount.com
echo "=== $PRJ"
gcloud services enable firebasehosting.googleapis.com iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com --project $PRJ -q
api -X POST "$H/projects/$PRJ/sites?siteId=$PRJ" -d '{}' | jq -c '{name,defaultUrl,error:.error.message}'
gcloud iam workload-identity-pools create github --project $PRJ --location global --display-name GitHub -q 2>&1 | tail -1
gcloud iam workload-identity-pools providers create-oidc github --project $PRJ --location global --workload-identity-pool github --display-name "GitHub Actions" --issuer-uri https://token.actions.githubusercontent.com --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.repository_id=assertion.repository_id" --attribute-condition "assertion.repository_id=='$RID'" -q 2>&1 | tail -1
gcloud iam service-accounts create github-deploy --project $PRJ --display-name "GitHub Actions Hosting deploy" -q 2>&1 | tail -1
sleep 5
for R in roles/firebasehosting.admin roles/serviceusage.serviceUsageConsumer roles/firebase.viewer; do gcloud projects add-iam-policy-binding $PRJ --member serviceAccount:$SA --role $R --condition None -q >/dev/null && echo "role $R ok"; done
PN=$(gcloud projects describe $PRJ --format 'value(projectNumber)')
gcloud iam service-accounts add-iam-policy-binding $SA --project $PRJ --role roles/iam.workloadIdentityUser --member "principalSet://iam.googleapis.com/projects/$PN/locations/global/workloadIdentityPools/github/attribute.repository_id/$RID" -q >/dev/null && echo "wif bind ok"
echo "VARS $REPO GCP_WIF_PROVIDER=projects/$PN/locations/global/workloadIdentityPools/github/providers/github FIREBASE_DEPLOY_SA=$SA"
api -X POST "$H/projects/$PRJ/sites/$PRJ/customDomains?customDomainId=$P.reckip.com" -d '{}' | jq -c '{name,error:.error.message}'
C=https://identitytoolkit.googleapis.com/admin/v2/projects/$PRJ/config
D=$(api $C | jq -c --arg d "$P.reckip.com" '{authorizedDomains:((.authorizedDomains + [$d]) | unique)}')
api -X PATCH "$C?updateMask=authorizedDomains" -d "$D" | jq -c .authorizedDomains
done
PRJ=reckip-spend-prod
echo "=== www"
api -X POST "$H/projects/$PRJ/sites?siteId=reckip-www" -d '{}' | jq -c '{name,defaultUrl,error:.error.message}'
for d in reckip.com www.reckip.com; do B='{}'; [ $d = www.reckip.com ] && B='{"redirectTarget":"reckip.com"}'; api -X POST "$H/projects/$PRJ/sites/reckip-www/customDomains?customDomainId=$d" -d "$B" | jq -c '{name,error:.error.message}'; done
