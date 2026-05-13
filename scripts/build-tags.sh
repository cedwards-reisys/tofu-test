#!/usr/bin/env bash
# Print the set of tags that should be applied to the image, based on VERSION.
# Usage:
#   $(build-tags.sh) -> space-separated list of -t args
# Designed to be fed directly into `docker build`:
#   docker build $(scripts/build-tags.sh) .
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION_FILE="${ROOT}/VERSION"

get() { grep -E "^${1}=" "${VERSION_FILE}" | cut -d= -f2; }

TOFU=$(get tofu)
CHECKOV=$(get checkov)
TFLINT=$(get tflint)
SCHEMA=$(get image-schema)

REPO="${IMAGE_REPO:-tofu-test}"

# Full matrix tag — highly specific, never moves.
MATRIX="${REPO}:tofu${TOFU}-checkov${CHECKOV}-tflint${TFLINT}-s${SCHEMA}"
# Schema-pinned alias — moves with tool upgrades inside the same schema.
STABLE="${REPO}:stable-s${SCHEMA}"
# Local convenience tag.
LOCAL="${REPO}:local"

printf -- '-t %s -t %s -t %s' "${MATRIX}" "${STABLE}" "${LOCAL}"
