#!/bin/bash
# One-time setup of text messages, then a normal deploy. The number is typed here and never saved in the repository.
set -euo pipefail
cd "$(dirname "$0")"
export AWS_REGION=eu-north-1 AWS_PAGER=""
[ "$(aws sts get-caller-identity --query Account --output text)" = 552687213402 ] || { echo "Wrong AWS account"; exit 1; }
while :; do
  read -rp "Your mobile number (for example +46701234567): " PHONE
  PHONE=$(tr -d ' ()-' <<<"$PHONE")
  case "$PHONE" in 00*) PHONE="+${PHONE:2}";; 0*) PHONE="+46${PHONE:1}";; esac
  [[ "$PHONE" =~ ^\+[1-9][0-9]{6,14}$ ]] && break
  echo "That doesn't look like a mobile number. Try again."
done
export PHONE
# New AWS accounts may only text numbers that have been verified with a code.
if [ "$(aws sns get-sms-sandbox-account-status --query IsInSandbox --output text)" = True ]; then
  state() { aws sns list-sms-sandbox-phone-numbers --query "PhoneNumbers[?PhoneNumber=='$PHONE'].Status" --output text; }
  if [ "$(state)" != Verified ]; then
    aws sns create-sms-sandbox-phone-number --phone-number "$PHONE" --language-code en-US
    echo "AWS has texted you a verification code."
    until read -rp "Code from the text message: " OTP && aws sns verify-sms-sandbox-phone-number --phone-number "$PHONE" --one-time-password "$OTP"; do echo "That did not work. Try again."; done
  fi
  echo "Number verified"
fi
./deploy.sh
