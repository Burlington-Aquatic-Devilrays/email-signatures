#!/usr/bin/env bash
# One-time Google Cloud setup so the GitHub Actions workflow can update signatures with no stored key.
# Run it in Google Cloud Shell (https://shell.cloud.google.com) signed in as a club super admin:
#   bash cloud-shell-setup.sh
# Safe to run again: steps that already exist are skipped.
set -euo pipefail

PROJECT_ID="gam-project-72yoi"
SA_NAME="signature-bot"
GITHUB_REPO="Burlington-Aquatic-Devilrays/email-signatures"
POOL_ID="github"
PROVIDER_ID="github-actions"

SA_EMAIL="${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
gcloud config set project "$PROJECT_ID" >/dev/null
PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"

echo "== Enabling APIs"
gcloud services enable iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com \
  gmail.googleapis.com sheets.googleapis.com

echo "== Service account $SA_EMAIL (no key is created)"
gcloud iam service-accounts describe "$SA_EMAIL" >/dev/null 2>&1 || \
  gcloud iam service-accounts create "$SA_NAME" \
    --display-name="Email signature bot (GitHub Actions)" \
    --description="Updates Gmail signatures from the email-signatures repo; keyless via Workload Identity Federation"

# GAM's keyless mode signs its domain-wide delegation requests with IAM signJwt as this account.
gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
  --member="serviceAccount:${SA_EMAIL}" --role="roles/iam.serviceAccountTokenCreator" >/dev/null

echo "== Workload identity pool and GitHub provider"
gcloud iam workload-identity-pools describe "$POOL_ID" --location=global >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools create "$POOL_ID" --location=global --display-name="GitHub Actions"

# Only workflows running on the main branch of this one repository can sign in.
gcloud iam workload-identity-pools providers describe "$PROVIDER_ID" \
    --location=global --workload-identity-pool="$POOL_ID" >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER_ID" \
    --location=global --workload-identity-pool="$POOL_ID" \
    --display-name="email-signatures repo" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.ref=assertion.ref" \
    --attribute-condition="assertion.repository=='${GITHUB_REPO}' && assertion.ref=='refs/heads/main'"

gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL_ID}/attribute.repository/${GITHUB_REPO}" >/dev/null

CLIENT_ID="$(gcloud iam service-accounts describe "$SA_EMAIL" --format='value(uniqueId)')"

cat <<EOF

================ Done. Copy these into GitHub ================
Repo > Settings > Secrets and variables > Actions > Variables tab > New repository variable

  GCP_WORKLOAD_IDENTITY_PROVIDER = projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL_ID}/providers/${PROVIDER_ID}
  GCP_SERVICE_ACCOUNT            = ${SA_EMAIL}
  GCP_SERVICE_ACCOUNT_CLIENT_ID  = ${CLIENT_ID}

Then in the Google Admin console > Security > Access and data control > API controls >
Manage Domain Wide Delegation > Add new:
  Client ID:    ${CLIENT_ID}
  OAuth scopes: https://www.googleapis.com/auth/gmail.settings.basic

And share the roster Google Sheet with ${SA_EMAIL} as Viewer,
then add its ID as the repository *secret* ROSTER_SHEET_ID (Secrets tab, not Variables).
===============================================================
EOF
