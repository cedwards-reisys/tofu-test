#!/usr/bin/env bash
# Orchestrate the full offline test pipeline.
# Each stage is independently skippable via env vars so you can iterate fast.
set -euo pipefail

WORKDIR="${WORKDIR:-/work}"
cd "${WORKDIR}"

SKIP_LINT="${SKIP_LINT:-0}"
SKIP_FMT="${SKIP_FMT:-0}"
SKIP_VALIDATE="${SKIP_VALIDATE:-0}"
SKIP_CHECKOV="${SKIP_CHECKOV:-0}"
SKIP_UNIT="${SKIP_UNIT:-0}"
SKIP_POLICY="${SKIP_POLICY:-0}"
SKIP_MOTO_COVERAGE="${SKIP_MOTO_COVERAGE:-0}"
SKIP_INTEGRATION="${SKIP_INTEGRATION:-0}"
SKIP_SNAPSHOT="${SKIP_SNAPSHOT:-0}"
SKIP_COST="${SKIP_COST:-1}"  # opt-in — requires INFRACOST_API_KEY

# Colorless banners — keeps CI logs grep-friendly.
step() { printf '\n===== %s =====\n' "$*"; }

if [[ "${SKIP_FMT}" != "1" ]]; then
  step "tofu fmt -check -recursive"
  tofu fmt -check -recursive
fi

if [[ "${SKIP_LINT}" != "1" ]]; then
  step "tflint"
  TFLINT_CONFIG_FILE=/etc/tflint.hcl tflint --recursive
fi

step "tofu init (cached providers, no backend)"
tofu init -input=false -backend=false

if [[ "${SKIP_VALIDATE}" != "1" ]]; then
  step "tofu validate"
  tofu validate
fi

if [[ "${SKIP_CHECKOV}" != "1" ]]; then
  step "checkov (static security & compliance)"
  # Scan raw HCL — catches issues before plan.
  # --download-external-modules=false keeps this fully offline.
  checkov \
    --config-file .checkov.yaml \
    --directory . \
    --download-external-modules false \
    --skip-download
fi

# Everything below needs moto running.
if [[ "${SKIP_UNIT}" != "1" || "${SKIP_INTEGRATION}" != "1" || "${SKIP_POLICY}" != "1" || "${SKIP_SNAPSHOT}" != "1" || "${SKIP_MOTO_COVERAGE}" != "1" ]]; then
  start-moto
  trap 'stop-moto || true' EXIT
fi

if [[ "${SKIP_UNIT}" != "1" ]]; then
  step "tofu test — unit (plan-only)"
  # Run every tests/<module>/unit.tftest.hcl; tofu test -filter takes multiple args.
  mapfile -t UNIT_FILES < <(find tests -name 'unit.tftest.hcl' | sort)
  if [[ ${#UNIT_FILES[@]} -eq 0 ]]; then
    echo "no unit test files found under tests/"
  else
    tofu test "${UNIT_FILES[@]/#/-filter=}"
  fi
fi

if [[ "${SKIP_POLICY}" != "1" || "${SKIP_MOTO_COVERAGE}" != "1" ]]; then
  step "generate plan json"
  tofu plan -out=/tmp/tfplan.binary -input=false >/dev/null
  tofu show -json /tmp/tfplan.binary >/tmp/tfplan.json
fi

if [[ "${SKIP_POLICY}" != "1" ]]; then
  step "checkov against plan json (catches issues with resolved references)"
  checkov \
    --config-file .checkov.yaml \
    --framework terraform_plan \
    --file /tmp/tfplan.json \
    --download-external-modules false

  step "conftest (org-specific rego policies)"
  conftest test --policy policies/ /tmp/tfplan.json
fi

if [[ "${SKIP_MOTO_COVERAGE}" != "1" ]]; then
  step "moto coverage check"
  /usr/local/share/tofu-test/scripts/moto-coverage-check.sh /tmp/tfplan.json
fi

if [[ "${SKIP_INTEGRATION}" != "1" ]]; then
  step "tofu test — integration (apply against moto)"
  # Reset moto state so integration tests start from a clean slate.
  /usr/local/share/tofu-test/scripts/reset-moto.sh
  mapfile -t INT_FILES < <(find tests -name 'integration.tftest.hcl' | sort)
  if [[ ${#INT_FILES[@]} -eq 0 ]]; then
    echo "no integration test files found under tests/"
  else
    tofu test "${INT_FILES[@]/#/-filter=}"
  fi
fi

if [[ "${SKIP_SNAPSHOT}" != "1" ]]; then
  step "plan snapshot regression"
  /usr/local/share/tofu-test/scripts/plan-snapshot.sh
fi

if [[ "${SKIP_COST}" != "1" ]]; then
  step "infracost (optional — requires INFRACOST_API_KEY)"
  /usr/local/share/tofu-test/scripts/cost-estimate.sh
fi

step "all stages passed"
