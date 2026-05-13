#!/usr/bin/env bash
set -euo pipefail

MOTO_PID_FILE="${MOTO_PID_FILE:-/tmp/moto.pid}"

if [[ ! -f "${MOTO_PID_FILE}" ]]; then
  echo "moto not running (no pid file)"
  exit 0
fi

pid="$(cat "${MOTO_PID_FILE}")"
if kill -0 "${pid}" 2>/dev/null; then
  kill "${pid}"
  # Give it a beat to exit cleanly.
  for _ in $(seq 1 20); do
    kill -0 "${pid}" 2>/dev/null || break
    sleep 0.1
  done
  kill -0 "${pid}" 2>/dev/null && kill -9 "${pid}" || true
fi
rm -f "${MOTO_PID_FILE}"
echo "moto stopped"
