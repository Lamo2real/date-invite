#!/bin/bash
# Upload the pages and refresh CloudFront. Needs BUCKET and DISTRIBUTION. Used by deploy.sh and GitHub Actions.
set -euo pipefail
cd "$(dirname "$0")"
put() { aws s3 cp --only-show-errors "$1" "s3://$BUCKET/$2" --content-type "text/html; charset=utf-8" --cache-control "public, max-age=60"; }

# person <link word> <name in the first question> <name after she says yes>
# Each name is fixed in its own page and appears nowhere else.
person() {
  local page key; page=$(mktemp)
  python3 make-person.py "$1" "$2" "$3" "$page"
  for key in "$1" "$(tr '[:lower:]' '[:upper:]' <<<"${1:0:1}")${1:1}"; do put "$page" "$key"; done
  rm -f "$page"
}

# Photos and fonts first, so no page is ever live without them.
aws s3 cp --only-show-errors --recursive img "s3://$BUCKET/img" --exclude "*" --include "*.webp" --content-type image/webp --cache-control "public, max-age=86400"
aws s3 cp --only-show-errors img/forhandsvisning.jpg "s3://$BUCKET/img/forhandsvisning.jpg" --content-type image/jpeg --cache-control "public, max-age=86400"
aws s3 cp --only-show-errors --recursive fonts "s3://$BUCKET/fonts" --exclude "*" --include "*.woff2" --content-type font/woff2 --cache-control "public, max-age=86400"
put index.html index.html
# One person per line: word|opening name|first name (PEOPLE in GitHub Actions, people.txt on the Mac).
PEOPLE=${PEOPLE:-$(cat people.txt)}
while IFS='|' read -r word formal first; do
  [ -z "$word" ] || person "$word" "$formal" "$first" </dev/null
done <<<"$PEOPLE"

ID=$(aws cloudfront create-invalidation --distribution-id "$DISTRIBUTION" --paths "/*" --query Invalidation.Id --output text)
aws cloudfront wait invalidation-completed --distribution-id "$DISTRIBUTION" --id "$ID"
echo "Pages published"
