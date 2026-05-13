#!/usr/bin/env bash
# Wipe moto state without restarting — useful between test cases.
# Uses python (already present for moto) instead of curl so the slim runtime
# doesn't need network tools.
set -euo pipefail
MOTO_PORT="${MOTO_PORT:-5000}"
python3 -c "
import urllib.request
req = urllib.request.Request('http://127.0.0.1:${MOTO_PORT}/moto-api/reset', method='POST')
urllib.request.urlopen(req).read()
"
echo "moto state reset"
