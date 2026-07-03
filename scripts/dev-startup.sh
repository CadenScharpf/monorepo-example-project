#!/usr/bin/env bash
# Dev startup handler: ensures services start on devcontainer open/rebuild with health gating.
# Idempotent: safe to call multiple times. Race-safe with startup lock.

set -euo pipefail

# Ensure log file exists and we can write startup messages to it
LOG_FILE="/tmp/pnpm-dev.log"
mkdir -p "$(dirname "$LOG_FILE")"

echo "[startup][begin] $(date)" | tee -a "$LOG_FILE" >&2

cd /app
set -a
source ./.env
set +a

WEB_BASE=${WEB_APP_1_BASE_PATH:-web-app-1}
WEB_PORT=${WEB_APP_1_PORT:-80}
SERVER_PORT=${SERVER_APP_1_PORT:-3000}

LOCK_DIR="/tmp/dev-startup.lock"

# Ensure only one startup sequence runs at a time
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  msg="[startup][info] startup already in progress"
  echo "$msg" | tee -a "$LOG_FILE" >&2
  exit 0
fi
trap "rmdir '$LOCK_DIR' 2>/dev/null || true" EXIT

msg="[startup][check] checking if services already healthy..."
echo "$msg" | tee -a "$LOG_FILE" >&2
if wget -q --spider "http://127.0.0.1:${WEB_PORT}/${WEB_BASE}/" 2>/dev/null ||
   wget -q --spider "http://127.0.0.1:18080/${WEB_BASE}/" 2>/dev/null; then
  if wget -q --spider "http://127.0.0.1:${SERVER_PORT}/health" 2>/dev/null ||
     wget -q --spider "http://127.0.0.1:18081/health" 2>/dev/null; then
    echo "[startup][ok] dev services already healthy" >> "$LOG_FILE"
    exit 0
  fi
fi

# Start services in background, properly detached from this script's process group
msg="[startup][start] launching pnpm dev..."
echo "$msg" | tee -a "$LOG_FILE" >&2

# Use setsid to create a new process group so SIGINT doesn't propagate
# Redirect stdout/stderr to log file
setsid bash -c 'pnpm dev' >>"$LOG_FILE" 2>&1 &
DEV_PID=$!
msg="[startup][pid] pnpm dev running as PID $DEV_PID"
echo "$msg" | tee -a "$LOG_FILE" >&2

# Wait for healthy status (up to 60s)
for attempt in $(seq 1 60); do
  if wget -q --spider "http://127.0.0.1:${WEB_PORT}/${WEB_BASE}/" 2>/dev/null ||
     wget -q --spider "http://127.0.0.1:18080/${WEB_BASE}/" 2>/dev/null; then
    if wget -q --spider "http://127.0.0.1:${SERVER_PORT}/health" 2>/dev/null ||
       wget -q --spider "http://127.0.0.1:18081/health" 2>/dev/null; then
      echo "[startup][ok] dev services healthy after ${attempt}s" >> "$LOG_FILE"
      exit 0
    fi
  fi
  sleep 1
done

echo "[startup][fail] dev services not healthy after 60s" >> "$LOG_FILE"
exit 1
