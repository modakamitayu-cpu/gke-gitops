#!/usr/bin/env bash
set -euo pipefail
: "${GITHUB_REPO:?Set owner/repo}"
for pair in WIF_PROVIDER:provider_name CI_SERVICE_ACCOUNT:ci_service_account GAR_IMAGE:image; do
  gh variable set "${pair%%:*}" --repo "$GITHUB_REPO" --body "$(terraform -chdir=infra output -raw "${pair#*:}")"
done
