#!/usr/bin/env bash
# Optional Infracost stage. Stub — no-op unless infracost is installed and
# INFRACOST_API_KEY is set. Documented here as the first-class path for cost
# guardrails so teams don't bolt it on divergently.
#
# To enable:
#   1. Install infracost in the image (add to Dockerfile). Infracost is
#      source-available under a commercial license for orgs with >$1M rev —
#      verify your licensing posture before baking it in.
#   2. Supply INFRACOST_API_KEY via CI secret.
#   3. Set SKIP_COST=0 in the pipeline env.
set -euo pipefail

WORKDIR="${WORKDIR:-/work}"
cd "${WORKDIR}"

if ! command -v infracost >/dev/null 2>&1; then
  echo "infracost not installed — skipping cost estimation"
  echo "(stub path — enable by adding infracost to the Dockerfile; see script header)"
  exit 0
fi

if [[ -z "${INFRACOST_API_KEY:-}" ]]; then
  echo "INFRACOST_API_KEY not set — skipping"
  exit 0
fi

infracost breakdown --path . --format table
# Fail the build if the diff exceeds a threshold (customize per team).
# infracost diff --path . --format json --compare-to infracost-base.json \
#   | jq -e '.diffTotalMonthlyCost | tonumber < 500' >/dev/null
