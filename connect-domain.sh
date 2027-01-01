#!/bin/bash
# Connects a domain registered in Route 53 in this account: connect-domain.sh example.com
set -euo pipefail
cd "$(dirname "$0")"
DOMAIN=$1; export DOMAIN AWS_PAGER=""
[ "$(aws sts get-caller-identity --query Account --output text)" = 552687213402 ] || { echo "Wrong AWS account"; exit 1; }
echo "Waiting for AWS to finish registering $DOMAIN (up to 20 minutes)"
for i in $(seq 1 80); do
  ZONE=$(aws route53 list-hosted-zones-by-name --dns-name "$DOMAIN." --max-items 1 --query "HostedZones[?Name=='$DOMAIN.'].Id" --output text | sed 's#.*/##')
  [ -n "$ZONE" ] && [ "$ZONE" != None ] && aws route53domains get-domain-detail --region us-east-1 --domain-name "$DOMAIN" >/dev/null 2>&1 && break
  [ "$i" = 80 ] && { echo "Not registered yet. Check your email from AWS, then run this again."; exit 1; }
  sleep 15
done
export ZONE
# CloudFront only takes certificates from us-east-1. Asking again returns the same one.
CERTIFICATE=$(aws acm request-certificate --region us-east-1 --domain-name "$DOMAIN" --subject-alternative-names "www.$DOMAIN" --validation-method DNS --idempotency-token dateinvite --query CertificateArn --output text); export CERTIFICATE
cert() { aws acm describe-certificate --region us-east-1 --certificate-arn "$CERTIFICATE" "$@"; }
until [ "$(cert --query 'length(Certificate.DomainValidationOptions[?ResourceRecord])' --output text)" = 2 ]; do sleep 3; done
CHANGES=$(cert --query 'Certificate.DomainValidationOptions[].ResourceRecord' --output json | python3 -c '
import json,sys
print(json.dumps({"Changes":[{"Action":"UPSERT","ResourceRecordSet":{"Name":r["Name"],"Type":r["Type"],"TTL":300,"ResourceRecords":[{"Value":r["Value"]}]}} for r in json.load(sys.stdin)]}))')
aws route53 change-resource-record-sets --hosted-zone-id "$ZONE" --change-batch "$CHANGES" >/dev/null
echo "Waiting for the security certificate (usually a few minutes)"
aws acm wait certificate-validated --region us-east-1 --certificate-arn "$CERTIFICATE"
./deploy.sh
echo "Connected: https://$DOMAIN"
