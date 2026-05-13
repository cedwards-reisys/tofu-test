#!/usr/bin/env bash
# Regression test: normalize `tofu show -json` and diff against a committed baseline.
# Update the baseline intentionally with: UPDATE_SNAPSHOT=1 plan-snapshot.sh
set -euo pipefail

WORKDIR="${WORKDIR:-/work}"
cd "${WORKDIR}"

BASELINE="${BASELINE:-snapshots/plan.baseline.json}"
CURRENT="/tmp/plan.current.json"

tofu plan -out=/tmp/tfplan.binary -input=false >/dev/null
tofu show -json /tmp/tfplan.binary >/tmp/plan.raw.json

# Strip volatile/computed fields that are server-assigned or timestamp-like.
# IMPORTANT: tags_all is intentionally KEPT — drift between declared and effective
# tags is exactly what we want to catch. Only strip fields that are guaranteed
# to differ across runs and carry no regression signal.
jq '{
  format_version,
  resource_changes: [
    .resource_changes[]? |
    {
      address,
      mode,
      type,
      name,
      provider_name,
      change: {
        actions: .change.actions,
        after: (.change.after // {} | del(
          .id,
          .arn,
          .unique_id,
          .create_date,
          .last_update_time,
          .bucket_domain_name,
          .bucket_regional_domain_name,
          .hosted_zone_id,
          .region
        ))
      }
    }
  ] | sort_by(.address)
}' /tmp/plan.raw.json >"${CURRENT}"

if [[ ! -f "${BASELINE}" || "${UPDATE_SNAPSHOT:-0}" == "1" ]]; then
  mkdir -p "$(dirname "${BASELINE}")"
  cp "${CURRENT}" "${BASELINE}"
  echo "baseline written: ${BASELINE}"
  exit 0
fi

if diff -u "${BASELINE}" "${CURRENT}"; then
  echo "plan matches baseline"
else
  echo "plan differs from baseline — review the diff above" >&2
  echo "to accept: UPDATE_SNAPSHOT=1 plan-snapshot.sh" >&2
  exit 1
fi
