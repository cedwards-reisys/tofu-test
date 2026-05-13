#!/usr/bin/env bash
# Start moto_server in the background, bound to localhost.
# No network egress — moto serves mocked AWS APIs entirely in-process.
set -euo pipefail

MOTO_PORT="${MOTO_PORT:-5000}"
MOTO_HOST="${MOTO_HOST:-0.0.0.0}"
MOTO_LOG="${MOTO_LOG:-/tmp/moto.log}"
MOTO_PID_FILE="${MOTO_PID_FILE:-/tmp/moto.pid}"

if [[ -f "${MOTO_PID_FILE}" ]] && kill -0 "$(cat "${MOTO_PID_FILE}")" 2>/dev/null; then
  echo "moto already running (pid $(cat "${MOTO_PID_FILE}"))"
  exit 0
fi

echo "starting moto_server on ${MOTO_HOST}:${MOTO_PORT} (log: ${MOTO_LOG})"
nohup moto_server -H "${MOTO_HOST}" -p "${MOTO_PORT}" >"${MOTO_LOG}" 2>&1 &
echo $! >"${MOTO_PID_FILE}"

# Wait for readiness with a pure-bash TCP probe — no DNS, works with --network=none.
for i in $(seq 1 50); do
  if (exec 3<>/dev/tcp/127.0.0.1/"${MOTO_PORT}") 2>/dev/null; then
    exec 3<&- 3>&-
    echo "moto ready"
    exit 0
  fi
  sleep 0.2
done

echo "moto failed to start; log:" >&2
cat "${MOTO_LOG}" >&2
exit 1
