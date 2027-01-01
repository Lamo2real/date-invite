#!/bin/bash
# Sets up or changes the AWS parts. Page updates don't need this: push to main and GitHub Actions publishes them.
set -euo pipefail
cd "$(dirname "$0")"
export AWS_REGION=eu-north-1 AWS_PAGER=""
# Use the get_session/assume_role credentials if present, otherwise the awslab profile.
if [ -n "${AWS_SESSION_TOKEN:-}" ]; then unset AWS_PROFILE; else export AWS_PROFILE=awslab; fi
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
[ "$ACCOUNT" = 552687213402 ] || { echo "Wrong AWS account: $ACCOUNT"; exit 1; }
out() { aws cloudformation describe-stacks --stack-name "$1" --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue" --output text; }

# Settings that are not given keep their value from the previous deploy.
SETTINGS=()
if [ -n "${PHONE:-}" ]; then SETTINGS+=("NotifyPhone=$PHONE"); fi
if [ -n "${DOMAIN:-}" ]; then SETTINGS+=("Domain=$DOMAIN" "Certificate=$CERTIFICATE" "Zone=$ZONE"); fi
aws cloudformation deploy --stack-name date-invite --template-file template.yaml --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
  ${SETTINGS[@]+--parameter-overrides "${SETTINGS[@]}"}
BUCKET=$(out date-invite BucketName); DISTRIBUTION=$(out date-invite DistributionId); URL=$(out date-invite Url)
export BUCKET DISTRIBUTION
./publish.sh
echo "URL: $URL"

# Only this repository's main branch may use the role.
SUBJECT="$(gh api repos/Lamo2real/date-invite/actions/oidc/customization/sub --jq .sub_claim_prefix):ref:refs/heads/main"
aws cloudformation deploy --stack-name date-invite-pipeline --template-file pipeline-role.yaml --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
  --parameter-overrides "Bucket=$BUCKET" "Distribution=$DISTRIBUTION" "Subject=$SUBJECT"
REPO=Lamo2real/date-invite
gh variable set AWS_ROLE_ARN --repo "$REPO" --body "$(out date-invite-pipeline RoleArn)"
gh variable set BUCKET --repo "$REPO" --body "$BUCKET"
gh variable set DISTRIBUTION --repo "$REPO" --body "$DISTRIBUTION"
gh secret set PEOPLE --repo "$REPO" < people.txt
gh variable set SITE_URL --repo "$REPO" --body "$URL"
echo "Pipeline ready"
