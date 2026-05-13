#!/usr/bin/env bash
# Container entrypoint: just dispatch to the requested command.
# Keeps the image usable both as a one-shot CI runner and an interactive shell.
set -euo pipefail

# If the first arg is a known helper, exec it. Otherwise exec whatever was passed
# (so `docker run ... bash` still works).
case "${1:-}" in
  run-tests|start-moto|stop-moto|tofu|tflint|conftest|bash|sh)
    exec "$@"
    ;;
  *)
    exec "$@"
    ;;
esac
